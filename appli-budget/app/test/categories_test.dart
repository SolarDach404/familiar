import 'package:budget/core/period.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

void main() {
  late AppDatabase db;
  late Repo repo;
  late int acc;
  setUp(() async {
    db = memoryDb();
    repo = Repo(db);
    acc = await db.into(db.accounts).insert(
        AccountsCompanion.insert(name: 'Courant', currency: 'EUR'));
  });
  tearDown(() => db.close());

  Future<int> tx(int? cat, int cents, {TxType type = TxType.expense, DateTime? d}) =>
      repo.saveTransaction(TransactionsCompanion.insert(
          type: type,
          accountId: acc,
          categoryId: Value(cat),
          amount: cents,
          date: d ?? DateTime(2026, 3, 10)));

  test('création, renommage, nom vide refusé', () async {
    final id = await repo.createCategory(name: ' Courses ', type: TxType.expense);
    expect((await repo.category(id))!.name, 'Courses');
    await repo.renameCategory(id, 'Alimentation');
    expect((await repo.category(id))!.name, 'Alimentation');
    expect(() => repo.createCategory(name: '  ', type: TxType.expense),
        throwsArgumentError);
    expect(() => repo.renameCategory(id, ''), throwsArgumentError);
  });

  test('sous-catégorie sur un seul niveau, même type', () async {
    final p = await repo.createCategory(name: 'Logement', type: TxType.expense);
    final k = await repo.createCategory(
        name: 'Loyer', type: TxType.expense, parentId: p);
    expect((await repo.category(k))!.parentId, p);
    expect(
        () => repo.createCategory(name: 'X', type: TxType.expense, parentId: k),
        throwsArgumentError);
    expect(
        () => repo.createCategory(name: 'Y', type: TxType.income, parentId: p),
        throwsArgumentError);
  });

  test('suppression avec réaffectation des opérations', () async {
    final a = await repo.createCategory(name: 'A', type: TxType.expense);
    final a1 = await repo.createCategory(name: 'A1', type: TxType.expense, parentId: a);
    final b = await repo.createCategory(name: 'B', type: TxType.expense);
    final t1 = await tx(a, 100), t2 = await tx(a1, 200);
    await repo.deleteCategory(a, reassignTo: b);
    expect(await repo.category(a), isNull);
    expect(await repo.category(a1), isNull, reason: 'sous-catégories supprimées');
    expect((await repo.transaction(t1))!.categoryId, b);
    expect((await repo.transaction(t2))!.categoryId, b);
  });

  test('suppression sans cible : opérations sans catégorie', () async {
    final a = await repo.createCategory(name: 'A', type: TxType.expense);
    final t1 = await tx(a, 100);
    await repo.deleteCategory(a);
    expect((await repo.transaction(t1))!.categoryId, isNull);
  });

  test('fusion : opérations et sous-catégories passent dans la cible', () async {
    final src = await repo.createCategory(name: 'Resto', type: TxType.expense);
    final srcKid = await repo.createCategory(
        name: 'Midi', type: TxType.expense, parentId: src);
    final dst = await repo.createCategory(name: 'Sorties', type: TxType.expense);
    final t = await tx(src, 500);
    await repo.mergeCategories(src, dst);
    expect(await repo.category(src), isNull);
    expect((await repo.transaction(t))!.categoryId, dst);
    expect((await repo.category(srcKid))!.parentId, dst);
    final inc = await repo.createCategory(name: 'Salaire', type: TxType.income);
    expect(() => repo.mergeCategories(dst, inc), throwsArgumentError);
  });

  test('réordonner et archiver', () async {
    final a = await repo.createCategory(name: 'A', type: TxType.expense);
    final b = await repo.createCategory(name: 'B', type: TxType.expense);
    final c = await repo.createCategory(name: 'C', type: TxType.expense);
    await repo.reorderCategories([c, a, b]);
    expect((await repo.categories()).map((x) => x.name), ['C', 'A', 'B']);
    await repo.archiveCategory(a, true);
    expect((await repo.categories()).map((x) => x.name), ['C', 'B']);
    expect((await repo.categories(includeArchived: true)).length, 3);
  });

  test('totaux des rapports : sous-catégories incluses dans le parent', () async {
    final p = await repo.createCategory(name: 'Logement', type: TxType.expense);
    final k = await repo.createCategory(name: 'Loyer', type: TxType.expense, parentId: p);
    final o = await repo.createCategory(name: 'Courses', type: TxType.expense);
    await tx(p, 1000);
    await tx(k, 65000);
    await tx(o, 4550);
    await tx(null, 300);
    await tx(o, 999, d: DateTime(2026, 4, 2)); // hors période
    final period = Period.containing(PeriodKind.month, DateTime(2026, 3, 15));
    final totals = await repo.totalsByCategory(period, TxType.expense);
    expect(totals.map((t) => [t.category?.name, t.total]).toList(), [
      ['Logement', 66000],
      ['Courses', 4550],
      [null, 300],
    ]);
    final detail = await repo.totalsByCategory(period, TxType.expense, rollUp: false);
    expect(detail.length, 4);
  });

  test('catégories les plus utilisées en premier', () async {
    final a = await repo.createCategory(name: 'A', type: TxType.expense);
    final b = await repo.createCategory(name: 'B', type: TxType.expense);
    await tx(b, 100, d: DateTime.now());
    await tx(b, 100, d: DateTime.now());
    await tx(a, 100, d: DateTime.now());
    expect((await repo.categoriesByUse(TxType.expense)).map((c) => c.id), [b, a]);
  });
}
