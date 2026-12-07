import 'package:budget/data/category_repository.dart';
import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository cats;
  late Repository repo;
  late int accountId;

  setUp(() async {
    db = memoryDb();
    cats = CategoryRepository(db);
    repo = Repository(db);
    accountId = await repo.addAccount(AccountsCompanion.insert(name: 'Courant'));
  });
  tearDown(() => db.close());

  Future<int> spend(int? cat, int cents, [String day = '2025-01-10']) => repo.addTransaction(
      TransactionsCompanion.insert(type: TxType.expense, accountId: accountId, amount: cents, day: day, categoryId: Value(cat)));

  Future<int?> catOf(int txId) async =>
      (await (db.select(db.transactions)..where((t) => t.id.equals(txId))).getSingle()).categoryId;

  test('création, renommage, nom vide refusé', () async {
    final id = await cats.create(name: '  Animaux ', type: TxType.expense, icon: 'pets', color: 0xFF00FF00, monthlyBudget: 5000);
    var c = await cats.byId(id);
    expect(c.name, 'Animaux');
    expect(c.icon, 'pets');
    expect((await cats.budgets())[id], 5000);
    await cats.rename(id, 'Chat');
    c = await cats.byId(id);
    expect(c.name, 'Chat');
    expect(() => cats.create(name: ' ', type: TxType.expense), throwsArgumentError);
  });

  test('sous-catégorie : un seul niveau, même type', () async {
    final food = await cats.create(name: 'Nourriture', type: TxType.expense);
    final resto = await cats.create(name: 'Restaurant', type: TxType.expense, parentId: food);
    expect((await cats.byId(resto)).parentId, food);
    expect(() => cats.create(name: 'Trop profond', type: TxType.expense, parentId: resto), throwsArgumentError);
    expect(() => cats.create(name: 'Revenu', type: TxType.income, parentId: food), throwsArgumentError);
    final tree = CategoryRepository.tree(await cats.all(), TxType.expense);
    expect(tree.single.children.single.name, 'Restaurant');
  });

  test('suppression avec réaffectation (sous-catégories comprises)', () async {
    final a = await cats.create(name: 'A', type: TxType.expense);
    final a1 = await cats.create(name: 'A1', type: TxType.expense, parentId: a);
    final b = await cats.create(name: 'B', type: TxType.expense);
    final t1 = await spend(a, 100);
    final t2 = await spend(a1, 200);
    await cats.delete(a, reassignTo: b);
    expect(await catOf(t1), b);
    expect(await catOf(t2), b);
    expect((await cats.all()).map((c) => c.name), ['B']);
    expect(() => cats.delete(b, reassignTo: b), throwsArgumentError);
  });

  test('suppression sans réaffectation → sans catégorie', () async {
    final a = await cats.create(name: 'A', type: TxType.expense);
    final t = await spend(a, 100);
    await cats.delete(a);
    expect(await catOf(t), isNull);
  });

  test('fusion', () async {
    final a = await cats.create(name: 'Café', type: TxType.expense);
    final a1 = await cats.create(name: 'Expresso', type: TxType.expense, parentId: a);
    final b = await cats.create(name: 'Restaurant', type: TxType.expense);
    final t = await spend(a, 300);
    await cats.merge(a, b);
    expect(await catOf(t), b);
    expect((await cats.byId(a1)).parentId, b);
    expect((await cats.all()).any((c) => c.id == a), isFalse);
    final inc = await cats.create(name: 'Salaire', type: TxType.income);
    expect(() => cats.merge(b, inc), throwsArgumentError);
  });

  test('archivage et ordre', () async {
    final a = await cats.create(name: 'A', type: TxType.expense);
    final b = await cats.create(name: 'B', type: TxType.expense);
    final c = await cats.create(name: 'C', type: TxType.expense);
    await cats.reorder([c, a, b]);
    expect((await cats.all()).map((x) => x.name), ['C', 'A', 'B']);
    await cats.setArchived(a, true);
    expect((await cats.all(includeArchived: false)).map((x) => x.name), ['C', 'B']);
  });

  test('totaux des rapports incluent les sous-catégories', () async {
    final food = await cats.create(name: 'Nourriture', type: TxType.expense);
    final resto = await cats.create(name: 'Restaurant', type: TxType.expense, parentId: food);
    await spend(food, 1000);
    await spend(resto, 2500);
    await spend(null, 700);
    await spend(food, 9999, '2025-03-01'); // hors période
    final totals = await cats.totalsByTopCategory(TxType.expense, '2025-01-01', '2025-01-31');
    expect(totals[food], 3500);
    expect(totals[null], 700);
    expect(totals.containsKey(resto), isFalse);
    final views = await repo.transactions(TxFilter(categoryIds: {food}, fromDay: '2025-01-01', toDay: '2025-01-31'));
    expect(views.length, 2);
  });

  test('modèles au premier lancement, une seule fois', () async {
    await cats.seedDefaults();
    final n = (await cats.all()).length;
    expect(n, greaterThan(10));
    await cats.seedDefaults();
    expect((await cats.all()).length, n);
  });

  test('les plus utilisées en premier', () async {
    final a = await cats.create(name: 'A', type: TxType.expense);
    final b = await cats.create(name: 'B', type: TxType.expense);
    await spend(b, 1);
    await spend(b, 1);
    await spend(a, 1);
    expect((await cats.mostUsed(TxType.expense)).first.id, b);
  });
}
