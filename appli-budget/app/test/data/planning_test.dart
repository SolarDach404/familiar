import 'package:budget/core/dates.dart';
import 'package:budget/core/money.dart';
import 'package:budget/data/category_repository.dart';
import 'package:budget/data/database.dart';
import 'package:budget/data/planning.dart';
import 'package:budget/data/repository.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late Repository repo;
  late PlanningRepository plan;
  late int acc;

  setUp(() async {
    db = memoryDb();
    repo = Repository(db);
    plan = PlanningRepository(db, repo);
    acc = await repo.addAccount(AccountsCompanion.insert(name: 'Courant'));
  });
  tearDown(() => db.close());

  RecurringRule rule(Frequency f, String start, {int every = 1, String? end}) => RecurringRule(
        id: 1, type: TxType.expense, accountId: 1, amount: 100, note: '', frequency: f, every: every,
        startDay: start, endDay: end, time: '09:00', mode: RecurringMode.auto, enabled: true);

  test('échéances mensuelles (31 → fin de mois), hebdo, fin', () {
    final m = occurrences(rule(Frequency.month, '2025-01-31'), DateTime(2025, 1, 1), DateTime(2025, 4, 30));
    expect(m.map(dayKey), ['2025-01-31', '2025-02-28', '2025-03-31', '2025-04-30']);
    final w = occurrences(rule(Frequency.week, '2025-01-01', every: 2), DateTime(2025, 1, 10), DateTime(2025, 2, 1));
    expect(w.map(dayKey), ['2025-01-15', '2025-01-29']);
    final e = occurrences(rule(Frequency.day, '2025-01-01', end: '2025-01-03'), DateTime(2025, 1, 1), DateTime(2025, 12, 1));
    expect(e.length, 3);
  });

  test('création automatique et rappel à confirmer, idempotent', () async {
    await plan.addRule(RecurringRulesCompanion.insert(
        type: TxType.expense, accountId: acc, amount: 65000, frequency: Frequency.month,
        startDay: '2025-01-05', mode: RecurringMode.auto, note: const Value('Loyer')));
    await plan.addRule(RecurringRulesCompanion.insert(
        type: TxType.expense, accountId: acc, amount: 1000, frequency: Frequency.month,
        startDay: '2025-01-10', mode: RecurringMode.remind));
    final created = await plan.materializeDue(DateTime(2025, 3, 6));
    expect(created.length, 3 + 2);
    expect((await repo.balances())[acc], -3 * 65000);
    final planned = await repo.transactions(const TxFilter(status: TxStatus.planned));
    expect(planned.length, 2);
    expect(await plan.materializeDue(DateTime(2025, 3, 6)), isEmpty);
  });

  test('remise en marche après une pause : pas de rattrapage', () async {
    final id = await plan.addRule(RecurringRulesCompanion.insert(
        type: TxType.expense, accountId: acc, amount: 500, frequency: Frequency.day, startDay: '2025-01-01', mode: RecurringMode.auto));
    await plan.materializeDue(DateTime(2025, 1, 3)); // 3 opérations
    var r = await (db.select(db.recurringRules)..where((x) => x.id.equals(id))).getSingle();
    await plan.updateRule(r.copyWith(enabled: false));
    r = await (db.select(db.recurringRules)..where((x) => x.id.equals(id))).getSingle();
    await plan.updateRule(r.copyWith(enabled: true), now: DateTime(2025, 1, 20));
    await plan.materializeDue(DateTime(2025, 1, 20));
    final days = (await db.select(db.transactions).get()).map((t) => t.day).toList()..sort();
    expect(days, ['2025-01-01', '2025-01-02', '2025-01-03', '2025-01-20']);
  });

  test('prévision : réel + prévues + récurrences futures', () async {
    await repo.addTransaction(TransactionsCompanion.insert(type: TxType.income, accountId: acc, amount: 200000, day: '2025-01-01'));
    await repo.addTransaction(TransactionsCompanion.insert(
        type: TxType.expense, accountId: acc, amount: 5000, day: '2025-01-20', status: const Value(TxStatus.planned)));
    await plan.addRule(RecurringRulesCompanion.insert(
        type: TxType.expense, accountId: acc, amount: 65000, frequency: Frequency.month,
        startDay: '2025-02-05', mode: RecurringMode.auto));
    final now = DateTime(2025, 1, 15);
    final f = await plan.forecastBalances(DateTime(2025, 3, 31), now: now);
    expect(f[acc], 200000 - 5000 - 2 * 65000);
    expect((await plan.forecastTotal(DateTime(2025, 1, 31), 'EUR', now: now)), const Money(195000, 'EUR'));
  });

  test('budgets : 80 % puis 100 %, sous-catégories comptées', () async {
    final cats = CategoryRepository(db);
    final food = await cats.create(name: 'Nourriture', type: TxType.expense, monthlyBudget: 10000);
    final resto = await cats.create(name: 'Resto', type: TxType.expense, parentId: food);
    Future<void> spend(int c, int cents) => repo.addTransaction(
        TransactionsCompanion.insert(type: TxType.expense, accountId: acc, amount: cents, day: '2025-01-10', categoryId: Value(c)));
    final p = Period.around(PeriodKind.month, DateTime(2025, 1, 10));
    await spend(food, 5000);
    expect((await plan.budgetStatus(p, 'EUR')).single.level, 0);
    await spend(resto, 3500);
    final s = (await plan.budgetStatus(p, 'EUR')).single;
    expect(s.spent, 8500);
    expect(s.level, 1);
    await spend(food, 1500);
    expect((await plan.budgetStatus(p, 'EUR')).single.level, 2);
  });
}
