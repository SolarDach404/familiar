import 'package:drift/drift.dart';

import 'database.dart';

/// Catégorie avec ses sous-catégories (un seul niveau).
class CategoryNode {
  const CategoryNode(this.category, this.children);
  final Category category;
  final List<Category> children;
}

/// Toutes les opérations sur les catégories : création, renommage, suppression
/// avec réaffectation, fusion, archivage, ordre, sous-catégories, budgets.
class CategoryRepository {
  CategoryRepository(this.db);
  final AppDatabase db;

  Stream<List<Category>> watchAll({bool includeArchived = false}) {
    final q = db.select(db.categories)
      ..orderBy([(c) => OrderingTerm.asc(c.position), (c) => OrderingTerm.asc(c.id)]);
    if (!includeArchived) q.where((c) => c.archived.equals(false));
    return q.watch();
  }

  Future<List<Category>> all({bool includeArchived = true}) {
    final q = db.select(db.categories)..orderBy([(c) => OrderingTerm.asc(c.position), (c) => OrderingTerm.asc(c.id)]);
    if (!includeArchived) q.where((c) => c.archived.equals(false));
    return q.get();
  }

  Future<Category> byId(int id) => (db.select(db.categories)..where((c) => c.id.equals(id))).getSingle();

  /// Arbre (parents puis enfants) pour un type.
  static List<CategoryNode> tree(List<Category> cats, TxType type) {
    final ofType = cats.where((c) => c.type == type).toList();
    return [
      for (final p in ofType.where((c) => c.parentId == null))
        CategoryNode(p, ofType.where((c) => c.parentId == p.id).toList()),
    ];
  }

  /// Catégories les plus utilisées en premier (ajout rapide).
  Future<List<Category>> mostUsed(TxType type) => (db.select(db.categories)
        ..where((c) => c.type.equalsValue(type) & c.archived.equals(false))
        ..orderBy([(c) => OrderingTerm.desc(c.useCount), (c) => OrderingTerm.asc(c.position)]))
      .get();

  Future<int> create({
    required String name,
    required TxType type,
    String icon = 'category',
    int color = 0xFF9E9E9E,
    int? parentId,
    int? monthlyBudget,
  }) =>
      db.transaction(() async {
        final trimmed = name.trim();
        if (trimmed.isEmpty) throw ArgumentError('Nom vide');
        if (parentId != null) {
          final parent = await byId(parentId);
          if (parent.parentId != null) throw ArgumentError('Un seul niveau de sous-catégories');
          if (parent.type != type) throw ArgumentError('Type différent du parent');
        }
        final pos = await _nextPosition(type, parentId);
        final id = await db.into(db.categories).insert(CategoriesCompanion.insert(
              name: trimmed,
              type: type,
              icon: Value(icon),
              color: Value(color),
              parentId: Value(parentId),
              position: Value(pos),
            ));
        if (monthlyBudget != null && monthlyBudget > 0) await setBudget(id, monthlyBudget);
        return id;
      });

  Future<int> _nextPosition(TxType type, int? parentId) async {
    final row = await db.customSelect(
      'SELECT COALESCE(MAX(position), -1) + 1 AS p FROM categories WHERE type = ? AND parent_id IS ?',
      variables: [Variable.withInt(type.index), Variable(parentId)],
    ).getSingle();
    return row.read<int>('p');
  }

  Future<void> rename(int id, String name) {
    final t = name.trim();
    if (t.isEmpty) throw ArgumentError('Nom vide');
    return (db.update(db.categories)..where((c) => c.id.equals(id))).write(CategoriesCompanion(name: Value(t)));
  }

  Future<void> update(int id, {String? name, String? icon, int? color, bool? archived}) =>
      (db.update(db.categories)..where((c) => c.id.equals(id))).write(CategoriesCompanion(
        name: name == null ? const Value.absent() : Value(name.trim()),
        icon: icon == null ? const Value.absent() : Value(icon),
        color: color == null ? const Value.absent() : Value(color),
        archived: archived == null ? const Value.absent() : Value(archived),
      ));

  Future<void> setArchived(int id, bool archived) => update(id, archived: archived);

  /// Supprime [id]. Ses opérations (et celles de ses sous-catégories) vont dans
  /// [reassignTo] (ou « Sans catégorie » si null). Les sous-catégories sont supprimées aussi.
  Future<void> delete(int id, {int? reassignTo}) => db.transaction(() async {
        final children = await (db.select(db.categories)..where((c) => c.parentId.equals(id))).get();
        final ids = [id, ...children.map((c) => c.id)];
        if (reassignTo != null && ids.contains(reassignTo)) {
          throw ArgumentError('La catégorie de réaffectation est supprimée aussi');
        }
        await (db.update(db.transactions)..where((t) => t.categoryId.isIn(ids)))
            .write(TransactionsCompanion(categoryId: Value(reassignTo)));
        await (db.update(db.recurringRules)..where((t) => t.categoryId.isIn(ids)))
            .write(RecurringRulesCompanion(categoryId: Value(reassignTo)));
        await (db.delete(db.budgets)..where((b) => b.categoryId.isIn(ids))).go();
        await (db.delete(db.categories)..where((c) => c.id.isIn(ids))).go();
      });

  /// Fusionne [source] dans [target] : opérations, récurrences et sous-catégories
  /// passent dans [target], puis [source] est supprimée.
  Future<void> merge(int source, int target) => db.transaction(() async {
        if (source == target) return;
        final s = await byId(source);
        final t = await byId(target);
        if (s.type != t.type) throw ArgumentError('Types différents');
        if (t.parentId == source) throw ArgumentError('Impossible de fusionner dans sa propre sous-catégorie');
        await (db.update(db.transactions)..where((x) => x.categoryId.equals(source)))
            .write(TransactionsCompanion(categoryId: Value(target)));
        await (db.update(db.recurringRules)..where((x) => x.categoryId.equals(source)))
            .write(RecurringRulesCompanion(categoryId: Value(target)));
        // Sous-catégories de la source : rattachées à la cible (ou à son parent si la cible est une sous-catégorie).
        await (db.update(db.categories)..where((x) => x.parentId.equals(source)))
            .write(CategoriesCompanion(parentId: Value(t.parentId ?? target)));
        await db.customStatement('UPDATE categories SET use_count = use_count + ? WHERE id = ?', [s.useCount, target]);
        await (db.delete(db.budgets)..where((b) => b.categoryId.equals(source))).go();
        await (db.delete(db.categories)..where((c) => c.id.equals(source))).go();
      });

  /// Change le parent (null = catégorie principale).
  Future<void> setParent(int id, int? parentId) => db.transaction(() async {
        if (parentId != null) {
          final p = await byId(parentId);
          final c = await byId(id);
          if (p.parentId != null || p.id == id) throw ArgumentError('Un seul niveau de sous-catégories');
          final hasChildren = await (db.select(db.categories)..where((x) => x.parentId.equals(id))).get();
          if (hasChildren.isNotEmpty) throw ArgumentError('Cette catégorie a déjà des sous-catégories');
          if (p.type != c.type) throw ArgumentError('Type différent');
        }
        await (db.update(db.categories)..where((x) => x.id.equals(id)))
            .write(CategoriesCompanion(parentId: Value(parentId)));
      });

  /// Enregistre l'ordre affiché (glisser-déposer).
  Future<void> reorder(List<int> orderedIds) => db.batch((b) {
        for (var i = 0; i < orderedIds.length; i++) {
          b.update(db.categories, CategoriesCompanion(position: Value(i)), where: (c) => c.id.equals(orderedIds[i]));
        }
      });

  // ---------- Budgets ----------
  Future<void> setBudget(int categoryId, int? cents) async {
    if (cents == null || cents <= 0) {
      await (db.delete(db.budgets)..where((b) => b.categoryId.equals(categoryId))).go();
    } else {
      await db.into(db.budgets).insert(
            BudgetsCompanion.insert(categoryId: categoryId, amount: cents),
            onConflict: DoUpdate((old) => BudgetsCompanion(amount: Value(cents)), target: [db.budgets.categoryId]),
          );
    }
  }

  Stream<Map<int, int>> watchBudgets() =>
      db.select(db.budgets).watch().map((rows) => {for (final b in rows) b.categoryId: b.amount});

  Future<Map<int, int>> budgets() => watchBudgets().first;

  /// Totaux payés par catégorie principale (sous-catégories incluses), entre deux jours inclus,
  /// en centimes de la devise de chaque compte converti par [convert].
  /// Clé null = « Sans catégorie ».
  Future<Map<int?, int>> totalsByTopCategory(
    TxType type,
    String fromDay,
    String toDay, {
    int Function(int cents, String currency)? convert,
    bool includePlanned = false,
  }) async {
    final rows = await db.customSelect(
      'SELECT COALESCE(c.parent_id, c.id) AS top, a.currency AS cur, SUM(t.amount) AS s '
      'FROM transactions t JOIN accounts a ON a.id = t.account_id '
      'LEFT JOIN categories c ON c.id = t.category_id '
      'WHERE t.type = ? AND t.day >= ? AND t.day <= ? AND (? OR t.status = 0) '
      'GROUP BY top, cur',
      variables: [
        Variable.withInt(type.index),
        Variable.withString(fromDay),
        Variable.withString(toDay),
        Variable.withBool(includePlanned),
      ],
      readsFrom: {db.transactions, db.categories, db.accounts},
    ).get();
    final out = <int?, int>{};
    for (final r in rows) {
      final top = r.read<int?>('top');
      final s = r.read<int>('s');
      final cur = r.read<String>('cur');
      out[top] = (out[top] ?? 0) + (convert == null ? s : convert(s, cur));
    }
    return out;
  }

  /// Totaux par catégorie exacte (sans regrouper les sous-catégories).
  Future<Map<int?, int>> totalsByCategory(TxType type, String fromDay, String toDay) async {
    final rows = await db.customSelect(
      'SELECT t.category_id AS cid, SUM(t.amount) AS s FROM transactions t '
      'WHERE t.type = ? AND t.day >= ? AND t.day <= ? AND t.status = 0 GROUP BY cid',
      variables: [Variable.withInt(type.index), Variable.withString(fromDay), Variable.withString(toDay)],
    ).get();
    return {for (final r in rows) r.read<int?>('cid'): r.read<int>('s')};
  }

  /// Modèles prêts à l'emploi (premier lancement, sauf si une sauvegarde est importée d'abord).
  Future<void> seedDefaults() => db.transaction(() async {
        final existing = await db.select(db.categories).get();
        if (existing.isNotEmpty) return;
        const exp = [
          ('Courses', 'shopping_cart', 0xFF43A047),
          ('Logement', 'home', 0xFF8D6E63),
          ('Transport', 'directions_bus', 0xFF1E88E5),
          ('Café & restaurant', 'restaurant', 0xFFFB8C00),
          ('Santé', 'favorite', 0xFFE53935),
          ('Loisirs', 'sports_esports', 0xFF8E24AA),
          ('Achats', 'shopping_bag', 0xFFD81B60),
          ('Factures', 'receipt_long', 0xFF546E7A),
          ('Éducation', 'school', 0xFF3949AB),
          ('Cadeaux', 'card_giftcard', 0xFFC2185B),
          ('Famille', 'family_restroom', 0xFF00897B),
          ('Sport', 'fitness_center', 0xFF7CB342),
          ('Autre', 'more_horiz', 0xFF757575),
        ];
        const inc = [
          ('Salaire', 'payments', 0xFF2E7D32),
          ('Cadeaux reçus', 'redeem', 0xFFAD1457),
          ('Intérêts', 'savings', 0xFF00838F),
          ('Autre', 'more_horiz', 0xFF757575),
        ];
        for (final (i, (n, ic, col)) in exp.indexed) {
          await db.into(db.categories).insert(CategoriesCompanion.insert(
              name: n, type: TxType.expense, icon: Value(ic), color: Value(col), position: Value(i)));
        }
        for (final (i, (n, ic, col)) in inc.indexed) {
          await db.into(db.categories).insert(CategoriesCompanion.insert(
              name: n, type: TxType.income, icon: Value(ic), color: Value(col), position: Value(i)));
        }
      });
}
