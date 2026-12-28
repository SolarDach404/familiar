import 'package:drift/drift.dart';

import '../core/money.dart';
import '../core/period.dart';
import 'db.dart';

/// Compte + solde calculé.
class AccountBalance {
  AccountBalance(this.account, this.balance, this.plannedDelta);
  final Account account;

  /// Solde réel (opérations payées + virements), centimes, devise du compte.
  final int balance;

  /// Somme des opérations prévues (non payées).
  final int plannedDelta;
}

/// Opération enrichie pour l'affichage.
class TxView {
  TxView(this.tx, this.account, this.category, this.parent);
  final Txn tx;
  final Account account;
  final Category? category;
  final Category? parent;

  int get signed => tx.type == TxType.income ? tx.amount : -tx.amount;
}

/// Virement avec ses deux comptes.
class TransferView {
  TransferView(this.transfer, this.from, this.to);
  final Transfer transfer;
  final Account from;
  final Account to;

  /// Effet sur les comptes [ids] : négatif s'il sort, positif s'il entre,
  /// null s'il reste entre eux ou si aucun compte n'est choisi.
  int? signedFor(Set<int> ids) {
    final out = ids.contains(from.id), in_ = ids.contains(to.id);
    if (out == in_) return null;
    return out ? -transfer.fromAmount : transfer.toAmount;
  }
}

/// Texte comparable pour la recherche : minuscules, sans accents.
String searchable(String s) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final b = StringBuffer();
  for (final ch in s.trim().toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString().replaceAll('œ', 'oe').replaceAll('æ', 'ae');
}

/// Total d'une catégorie (sous-catégories incluses) sur une période.
class CategoryTotal {
  CategoryTotal(this.category, this.total, this.count);
  final Category? category; // null = « Sans catégorie »
  final int total; // centimes, devise principale
  final int count;
}

/// Taux connus : conversion vers la devise principale.
class RateTable {
  RateTable(this.main, Iterable<Rate> rates) {
    for (final r in rates) {
      _m['${r.fromCurrency}>${r.toCurrency}'] = r.rateMicros;
    }
  }
  final String main;
  final _m = <String, int>{};

  /// Taux en millionièmes de [from] vers [to], ou null.
  int? rate(String from, String to) {
    if (from == to) return rateScale;
    final d = _m['$from>$to'];
    if (d != null) return d;
    final inv = _m['$to>$from'];
    if (inv != null && inv != 0) return roundHalfUp(rateScale * rateScale, inv);
    // Passage par la devise principale.
    if (from != main && to != main) {
      final a = rate(from, main), b = rate(main, to);
      if (a != null && b != null) return roundHalfUp(a * b, rateScale);
    }
    return null;
  }

  /// Convertit vers la devise principale. Sans taux connu : null.
  int? toMain(int cents, String currency) {
    final r = rate(currency, main);
    return r == null ? null : convertCents(cents, r);
  }
}

class Repo {
  Repo(this.db);
  final AppDatabase db;

  // ======================= Réglages =======================

  Future<String> mainCurrency() async =>
      await db.getSetting('mainCurrency') ?? 'EUR';

  Future<int> monthStartDay() async =>
      int.tryParse(await db.getSetting('monthStartDay') ?? '') ?? 1;

  Future<RateTable> rateTable() async =>
      RateTable(await mainCurrency(), await db.select(db.rates).get());

  // ======================= Comptes =======================

  Future<List<Account>> accounts({bool includeArchived = false}) {
    final q = db.select(db.accounts)
      ..orderBy([(a) => OrderingTerm(expression: a.position)]);
    if (!includeArchived) q.where((a) => a.archived.equals(false));
    return q.get();
  }

  /// Un seul compte favori (le compte par défaut) : l'ancien ne l'est plus.
  Future<int> saveAccount(AccountsCompanion c) => db.transaction(() async {
        if (c.favorite.present && c.favorite.value) {
          await db
              .update(db.accounts)
              .write(const AccountsCompanion(favorite: Value(false)));
        }
        if (c.id.present) {
          await (db.update(db.accounts)..where((a) => a.id.equals(c.id.value)))
              .write(c);
          return c.id.value;
        }
        final maxPos = await _maxPosition(db.accounts, db.accounts.position);
        return db
            .into(db.accounts)
            .insert(c.copyWith(position: Value(maxPos + 1)));
      });

  /// Supprime un compte et TOUTES ses opérations et virements.
  Future<void> deleteAccount(int id) => db.transaction(() async {
        await (db.delete(db.transactions)..where((t) => t.accountId.equals(id)))
            .go();
        await (db.delete(db.transfers)
              ..where((t) => t.fromAccountId.equals(id) | t.toAccountId.equals(id)))
            .go();
        final rules = await (db.select(db.recurringRules)
              ..where((t) => t.accountId.equals(id)))
            .get();
        for (final r in rules) {
          await deleteRule(r.id);
        }
        await (db.delete(db.accounts)..where((a) => a.id.equals(id))).go();
      });

  /// Supprime une récurrence. Les opérations déjà créées restent.
  Future<void> deleteRule(int id) => db.transaction(() async {
        // Sans cela, la base refuse de supprimer une récurrence déjà utilisée.
        await (db.update(db.transactions)
              ..where((t) => t.recurringId.equals(id)))
            .write(const TransactionsCompanion(recurringId: Value(null)));
        await (db.delete(db.recurringRules)..where((r) => r.id.equals(id)))
            .go();
      });

  /// Soldes de tous les comptes, jusqu'à [until] exclu (null = tout).
  Future<List<AccountBalance>> balances(
      {bool includeArchived = false, DateTime? until}) async {
    final accs = await accounts(includeArchived: includeArchived);
    final paid = <int, int>{}, planned = <int, int>{};
    final txQ = db.select(db.transactions);
    if (until != null) txQ.where((t) => t.date.isSmallerThanValue(until));
    for (final t in await txQ.get()) {
      final v = t.type == TxType.income ? t.amount : -t.amount;
      final m = t.status == TxStatus.paid ? paid : planned;
      m[t.accountId] = (m[t.accountId] ?? 0) + v;
    }
    final trQ = db.select(db.transfers);
    if (until != null) trQ.where((t) => t.date.isSmallerThanValue(until));
    for (final tr in await trQ.get()) {
      paid[tr.fromAccountId] = (paid[tr.fromAccountId] ?? 0) - tr.fromAmount;
      paid[tr.toAccountId] = (paid[tr.toAccountId] ?? 0) + tr.toAmount;
    }
    return [
      for (final a in accs)
        AccountBalance(a, paid[a.id] ?? 0, planned[a.id] ?? 0),
    ];
  }

  /// Total général (comptes inclus seulement) en devise principale.
  /// Renvoie aussi les devises sans taux connu.
  Future<(int total, Set<String> missing)> grandTotal(
      List<AccountBalance> list,
      {bool withPlanned = false}) async {
    final rates = await rateTable();
    var total = 0;
    final missing = <String>{};
    for (final b in list) {
      if (!b.account.includeInTotal || b.account.archived) continue;
      final v = b.balance + (withPlanned ? b.plannedDelta : 0);
      final c = rates.toMain(v, b.account.currency);
      if (c == null) {
        missing.add(b.account.currency);
      } else {
        total += c;
      }
    }
    return (total, missing);
  }

  // ======================= Catégories =======================

  Future<List<Category>> categories(
      {TxType? type, bool includeArchived = false}) {
    final q = db.select(db.categories)
      ..orderBy([
        (c) => OrderingTerm(expression: c.type),
        (c) => OrderingTerm(expression: c.position),
      ]);
    if (type != null) q.where((c) => c.type.equalsValue(type));
    if (!includeArchived) q.where((c) => c.archived.equals(false));
    return q.get();
  }

  Future<Category?> category(int id) =>
      (db.select(db.categories)..where((c) => c.id.equals(id)))
          .getSingleOrNull();

  Future<int> createCategory({
    required String name,
    required TxType type,
    String icon = 'category',
    int color = 0xFFE9C98B,
    int? parentId,
    int? monthlyBudget,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Nom vide');
    if (parentId != null) {
      final parent = await category(parentId);
      if (parent == null) throw ArgumentError('Parent introuvable');
      if (parent.parentId != null) {
        throw ArgumentError('Un seul niveau de sous-catégories');
      }
      if (parent.type != type) throw ArgumentError('Type différent du parent');
    }
    final maxPos = await _maxPosition(db.categories, db.categories.position);
    return db.into(db.categories).insert(CategoriesCompanion.insert(
          name: trimmed,
          type: type,
          icon: Value(icon),
          color: Value(color),
          parentId: Value(parentId),
          monthlyBudget: Value(monthlyBudget),
          position: Value(maxPos + 1),
        ));
  }

  Future<void> updateCategory(int id, CategoriesCompanion c) async {
    if (c.name.present && c.name.value.trim().isEmpty) {
      throw ArgumentError('Nom vide');
    }
    if (c.parentId.present && c.parentId.value != null) {
      final parent = await category(c.parentId.value!);
      final kids = await (db.select(db.categories)
            ..where((x) => x.parentId.equals(id)))
          .get();
      if (parent == null || parent.parentId != null || kids.isNotEmpty) {
        throw ArgumentError('Un seul niveau de sous-catégories');
      }
      if (parent.id == id) throw ArgumentError('Parent invalide');
      final self = await category(id);
      final type = c.type.present ? c.type.value : self?.type;
      if (parent.type != type) throw ArgumentError('Type différent du parent');
    }
    await (db.update(db.categories)..where((x) => x.id.equals(id))).write(c);
  }

  Future<void> renameCategory(int id, String name) =>
      updateCategory(id, CategoriesCompanion(name: Value(name.trim())));

  Future<void> archiveCategory(int id, bool archived) =>
      (db.update(db.categories)..where((x) => x.id.equals(id)))
          .write(CategoriesCompanion(archived: Value(archived)));

  /// Supprime [id]. Ses opérations (et celles de ses sous-catégories, qui
  /// sont supprimées aussi) vont dans [reassignTo] (null = sans catégorie).
  Future<void> deleteCategory(int id, {int? reassignTo}) =>
      db.transaction(() async {
        if (reassignTo == id) throw ArgumentError('Même catégorie');
        final kids = await (db.select(db.categories)
              ..where((x) => x.parentId.equals(id)))
            .get();
        final ids = [id, ...kids.map((k) => k.id)];
        if (reassignTo != null && ids.contains(reassignTo)) {
          throw ArgumentError('Impossible de réaffecter à une sous-catégorie');
        }
        await (db.update(db.transactions)..where((t) => t.categoryId.isIn(ids)))
            .write(TransactionsCompanion(categoryId: Value(reassignTo)));
        await (db.update(db.recurringRules)
              ..where((t) => t.categoryId.isIn(ids)))
            .write(RecurringRulesCompanion(categoryId: Value(reassignTo)));
        await (db.delete(db.categories)..where((x) => x.parentId.equals(id)))
            .go();
        await (db.delete(db.categories)..where((x) => x.id.equals(id))).go();
      });

  /// Fusionne [sourceId] dans [targetId] : opérations, récurrences et
  /// sous-catégories passent dans la cible, puis la source est supprimée.
  Future<void> mergeCategories(int sourceId, int targetId) =>
      db.transaction(() async {
        if (sourceId == targetId) throw ArgumentError('Même catégorie');
        final src = await category(sourceId);
        final dst = await category(targetId);
        if (src == null || dst == null) throw ArgumentError('Introuvable');
        if (src.type != dst.type) {
          throw ArgumentError('Dépense et revenu ne se fusionnent pas');
        }
        if (dst.parentId == sourceId) {
          throw ArgumentError('La cible est une sous-catégorie de la source');
        }
        await (db.update(db.transactions)
              ..where((t) => t.categoryId.equals(sourceId)))
            .write(TransactionsCompanion(categoryId: Value(targetId)));
        await (db.update(db.recurringRules)
              ..where((t) => t.categoryId.equals(sourceId)))
            .write(RecurringRulesCompanion(categoryId: Value(targetId)));
        // Les sous-catégories de la source : sous la cible si la cible est
        // de premier niveau, sinon sous le parent de la cible.
        final newParent = dst.parentId ?? targetId;
        await (db.update(db.categories)
              ..where((x) => x.parentId.equals(sourceId)))
            .write(CategoriesCompanion(parentId: Value(newParent)));
        await (db.delete(db.categories)..where((x) => x.id.equals(sourceId)))
            .go();
      });

  /// Réordonne : [orderedIds] dans le nouvel ordre.
  Future<void> reorderCategories(List<int> orderedIds) =>
      db.transaction(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          await (db.update(db.categories)
                ..where((x) => x.id.equals(orderedIds[i])))
              .write(CategoriesCompanion(position: Value(i)));
        }
      });

  Future<void> reorderAccounts(List<int> orderedIds) =>
      db.transaction(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          await (db.update(db.accounts)..where((x) => x.id.equals(orderedIds[i])))
              .write(AccountsCompanion(position: Value(i)));
        }
      });

  /// Catégories triées par usage récent (les plus utilisées d'abord).
  Future<List<Category>> categoriesByUse(TxType type) async {
    final cats = await categories(type: type);
    final since = DateTime.now().subtract(const Duration(days: 120));
    final count = db.transactions.id.count();
    final rows = await (db.selectOnly(db.transactions)
          ..addColumns([db.transactions.categoryId, count])
          ..where(db.transactions.date.isBiggerOrEqualValue(since) &
              db.transactions.categoryId.isNotNull())
          ..groupBy([db.transactions.categoryId]))
        .get();
    final uses = {
      for (final r in rows)
        r.read(db.transactions.categoryId)!: r.read(count) ?? 0
    };
    final sorted = [...cats];
    sorted.sort((a, b) {
      final d = (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0);
      return d != 0 ? d : a.position.compareTo(b.position);
    });
    return sorted;
  }

  // ======================= Opérations =======================

  Future<int> saveTransaction(TransactionsCompanion c) async {
    final now = DateTime.now();
    if (c.amount.present && c.amount.value <= 0) {
      throw ArgumentError('Montant positif attendu');
    }
    if (c.id.present) {
      await (db.update(db.transactions)..where((t) => t.id.equals(c.id.value)))
          .write(c.copyWith(modified: Value(now)));
      return c.id.value;
    }
    return db
        .into(db.transactions)
        .insert(c.copyWith(created: Value(now), modified: Value(now)));
  }

  Future<void> deleteTransaction(int id) =>
      (db.delete(db.transactions)..where((t) => t.id.equals(id))).go();

  Future<void> markPaid(int id) =>
      (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
          TransactionsCompanion(
              status: const Value(TxStatus.paid),
              modified: Value(DateTime.now())));

  Future<Txn?> transaction(int id) =>
      (db.select(db.transactions)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Opérations filtrées, enrichies, les plus récentes d'abord.
  Future<List<TxView>> transactions({
    Period? period,
    TxType? type,
    Set<int>? accountIds,
    Set<int>? categoryIds, // inclut les sous-catégories demandées
    bool uncategorizedOnly = false,
    TxStatus? status,
    String? text,
    int? minAmount,
    int? maxAmount,
    bool sortByAmount = false,
    int? limit,
  }) async {
    final q = db.select(db.transactions).join([
      innerJoin(db.accounts, db.accounts.id.equalsExp(db.transactions.accountId)),
      leftOuterJoin(
          db.categories, db.categories.id.equalsExp(db.transactions.categoryId)),
    ]);
    final t = db.transactions;
    if (period != null) {
      q.where(t.date.isBiggerOrEqualValue(period.start) &
          t.date.isSmallerThanValue(period.end));
    }
    if (type != null) q.where(t.type.equalsValue(type));
    if (accountIds != null && accountIds.isNotEmpty) {
      q.where(t.accountId.isIn(accountIds));
    }
    if (uncategorizedOnly) {
      q.where(t.categoryId.isNull());
    } else if (categoryIds != null && categoryIds.isNotEmpty) {
      q.where(t.categoryId.isIn(categoryIds));
    }
    if (status != null) q.where(t.status.equalsValue(status));
    if (minAmount != null) q.where(t.amount.isBiggerOrEqualValue(minAmount));
    if (maxAmount != null) q.where(t.amount.isSmallerOrEqualValue(maxAmount));
    q.orderBy(sortByAmount
        ? [OrderingTerm.desc(t.amount), OrderingTerm.desc(t.date)]
        : [OrderingTerm.desc(t.date), OrderingTerm.desc(t.id)]);
    // Le texte est cherché ici et non en SQL : SQLite ne sait pas que « É »
    // et « é » sont la même lettre, et prend « % » et « _ » pour des jokers.
    final wanted = searchable(text ?? '');
    if (limit != null && wanted.isEmpty) q.limit(limit);
    final rows = await q.get();
    final cats = {for (final c in await categories(includeArchived: true)) c.id: c};
    final views = rows.map((r) {
      final cat = r.readTableOrNull(db.categories);
      return TxView(r.readTable(t), r.readTable(db.accounts), cat,
          cat?.parentId == null ? null : cats[cat!.parentId]);
    });
    if (wanted.isEmpty) return views.toList();
    final found = views.where((v) => [
          v.tx.note,
          v.account.name,
          v.category?.name,
          v.parent?.name,
        ].any((x) => x != null && searchable(x).contains(wanted)));
    return (limit == null ? found : found.take(limit)).toList();
  }

  /// Totaux par catégorie de premier niveau (sous-catégories incluses),
  /// convertis en devise principale. Opérations payées seulement, sauf
  /// [withPlanned].
  Future<List<CategoryTotal>> totalsByCategory(Period period, TxType type,
      {bool withPlanned = false, Set<int>? accountIds, bool rollUp = true}) async {
    final list = await transactions(
        period: period, type: type, accountIds: accountIds);
    final rates = await rateTable();
    final totals = <int?, int>{}, counts = <int?, int>{};
    final byId = <int, Category>{};
    for (final v in list) {
      if (!withPlanned && v.tx.status != TxStatus.paid) continue;
      final top = rollUp ? (v.parent ?? v.category) : v.category;
      if (top != null) byId[top.id] = top;
      final key = top?.id;
      final amount = rates.toMain(v.tx.amount, v.account.currency) ?? 0;
      totals[key] = (totals[key] ?? 0) + amount;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final out = [
      for (final e in totals.entries)
        CategoryTotal(e.key == null ? null : byId[e.key], e.value, counts[e.key]!),
    ]..sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  /// Revenus et dépenses (payés) sur une période, en devise principale.
  Future<(int income, int expense)> incomeExpense(Period period,
      {Set<int>? accountIds, bool withPlanned = false}) async {
    final list = await transactions(period: period, accountIds: accountIds);
    final rates = await rateTable();
    var inc = 0, exp = 0;
    for (final v in list) {
      if (!withPlanned && v.tx.status != TxStatus.paid) continue;
      final a = rates.toMain(v.tx.amount, v.account.currency) ?? 0;
      if (v.tx.type == TxType.income) {
        inc += a;
      } else {
        exp += a;
      }
    }
    return (inc, exp);
  }

  /// Évolution du solde total (comptes inclus) jour par jour sur la période.
  Future<List<(DateTime, int)>> balanceCurve(Period period,
      {bool withPlanned = false}) async {
    final rates = await rateTable();
    final accs = {
      // Comme grandTotal : comptes archivés exclus.
      for (final a in await accounts(includeArchived: true))
        if (a.includeInTotal && !a.archived) a.id: a
    };
    final deltas = <DateTime, int>{};
    var start = 0;
    void add(DateTime d, int accountId, int v) {
      final a = accs[accountId];
      if (a == null) return;
      final c = rates.toMain(v, a.currency) ?? 0;
      if (d.isBefore(period.start)) {
        start += c;
      } else if (d.isBefore(period.end)) {
        final k = dateOnly(d);
        deltas[k] = (deltas[k] ?? 0) + c;
      }
    }

    for (final t in await (db.select(db.transactions)
          ..where((t) => t.date.isSmallerThanValue(period.end)))
        .get()) {
      if (!withPlanned && t.status != TxStatus.paid) continue;
      add(t.date, t.accountId, t.type == TxType.income ? t.amount : -t.amount);
    }
    for (final tr in await (db.select(db.transfers)
          ..where((t) => t.date.isSmallerThanValue(period.end)))
        .get()) {
      add(tr.date, tr.fromAccountId, -tr.fromAmount);
      add(tr.date, tr.toAccountId, tr.toAmount);
    }
    final out = <(DateTime, int)>[];
    var running = start;
    // Sans les prévues, la courbe s'arrête aujourd'hui (pas de plat trompeur).
    final today = dateOnly(DateTime.now());
    for (var d = period.start;
        d.isBefore(period.end) && (withPlanned || !d.isAfter(today));
        d = DateTime(d.year, d.month, d.day + 1)) {
      running += deltas[d] ?? 0;
      out.add((d, running));
    }
    return out;
  }

  // ======================= Virements =======================

  Future<int> saveTransfer(TransfersCompanion c) async {
    if (c.fromAccountId.present &&
        c.toAccountId.present &&
        c.fromAccountId.value == c.toAccountId.value) {
      throw ArgumentError('Comptes identiques');
    }
    if (c.id.present) {
      await (db.update(db.transfers)..where((t) => t.id.equals(c.id.value)))
          .write(c);
      return c.id.value;
    }
    return db.into(db.transfers).insert(c);
  }

  Future<void> deleteTransfer(int id) =>
      (db.delete(db.transfers)..where((t) => t.id.equals(id))).go();

  /// Virements avec leur compte de départ et d'arrivée, les plus récents
  /// d'abord. [accountIds] : un des deux comptes en fait partie.
  Future<List<TransferView>> transfers({
    Period? period,
    Set<int>? accountIds,
    String? text,
    int? minAmount,
    int? maxAmount,
    int? id,
    int? limit,
  }) async {
    final from = db.alias(db.accounts, 'fa'), to = db.alias(db.accounts, 'ta');
    final q = db.select(db.transfers).join([
      innerJoin(from, from.id.equalsExp(db.transfers.fromAccountId)),
      innerJoin(to, to.id.equalsExp(db.transfers.toAccountId)),
    ]);
    if (period != null) {
      q.where(db.transfers.date.isBiggerOrEqualValue(period.start) &
          db.transfers.date.isSmallerThanValue(period.end));
    }
    final t = db.transfers;
    if (id != null) q.where(t.id.equals(id));
    if (accountIds != null && accountIds.isNotEmpty) {
      q.where(t.fromAccountId.isIn(accountIds) | t.toAccountId.isIn(accountIds));
    }
    if (minAmount != null) q.where(t.fromAmount.isBiggerOrEqualValue(minAmount));
    if (maxAmount != null) q.where(t.fromAmount.isSmallerOrEqualValue(maxAmount));
    q.orderBy([OrderingTerm.desc(t.date), OrderingTerm.desc(t.id)]);
    final wanted = searchable(text ?? '');
    if (limit != null && wanted.isEmpty) q.limit(limit);
    return [
      for (final r in await q.get())
        if (TransferView(r.readTable(t), r.readTable(from), r.readTable(to))
            case final v
            when wanted.isEmpty ||
                [v.transfer.note, v.from.name, v.to.name, 'virement']
                    .any((x) => searchable(x).contains(wanted)))
          v,
    ];
  }

  // ======================= Taux =======================

  /// Enregistre un taux. L'ancien taux dans l'autre sens est supprimé, sinon
  /// il continuerait à servir à la place du nouveau.
  Future<void> setRate(String from, String to, int micros, {bool manual = true}) =>
      db.transaction(() async {
        await deleteRate(to, from);
        await db.into(db.rates).insertOnConflictUpdate(RatesCompanion.insert(
              fromCurrency: from,
              toCurrency: to,
              rateMicros: micros,
              updated: DateTime.now(),
              manual: Value(manual),
            ));
      });

  Future<void> deleteRate(String from, String to) => (db.delete(db.rates)
        ..where((r) => r.fromCurrency.equals(from) & r.toCurrency.equals(to)))
      .go();

  // ======================= Utilitaires =======================

  Future<int> _maxPosition(TableInfo table, GeneratedColumn<int> col) async {
    final max = col.max();
    final row = await (db.selectOnly(table)..addColumns([max])).getSingle();
    return row.read(max) ?? -1;
  }
}
