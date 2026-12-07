import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/core/dates.dart';
import 'package:budget/core/money.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late Repository repo;
  late Account eur, livret, usd;

  setUp(() async {
    db = memoryDb();
    repo = Repository(db);
    Future<Account> acc(String n, String cur, {bool inTotal = true}) async {
      final id = await repo.addAccount(AccountsCompanion.insert(name: n, currency: Value(cur), includeInTotal: Value(inTotal)));
      return (db.select(db.accounts)..where((a) => a.id.equals(id))).getSingle();
    }

    eur = await acc('Courant', 'EUR');
    livret = await acc('Livret', 'EUR', inTotal: false);
    usd = await acc('Voyage', 'USD');
  });
  tearDown(() => db.close());

  Future<void> tx(Account a, TxType t, int cents, String day, {TxStatus status = TxStatus.paid}) =>
      repo.addTransaction(TransactionsCompanion.insert(
          type: t, accountId: a.id, amount: cents, day: day, status: Value(status)));

  test('soldes : opérations payées et virements, prévues exclues', () async {
    await tx(eur, TxType.income, 120000, '2025-01-01');
    await tx(eur, TxType.expense, 4550, '2025-01-03');
    await tx(eur, TxType.expense, 9999, '2025-02-01', status: TxStatus.planned);
    await repo.addTransfer(from: eur, to: livret, fromAmount: 30000, day: '2025-01-10');
    await repo.addTransfer(from: eur, to: usd, fromAmount: 10000, toAmount: 10800, day: '2025-01-11');
    final b = await repo.balances();
    expect(b[eur.id], 120000 - 4550 - 30000 - 10000);
    expect(b[livret.id], 30000);
    expect(b[usd.id], 10800);
    final withPlanned = await repo.balances(includePlanned: true);
    expect(withPlanned[eur.id], b[eur.id]! - 9999);
    final atDay = await repo.balances(upToDay: '2025-01-05');
    expect(atDay[eur.id], 120000 - 4550);
  });

  test('total : comptes exclus ignorés, devises converties', () async {
    await tx(eur, TxType.income, 10000, '2025-01-01');
    await tx(livret, TxType.income, 50000, '2025-01-01');
    await tx(usd, TxType.income, 10800, '2025-01-01');
    await repo.setRate('EUR', 'USD', Rate.parse('1.08'));
    final total = await repo.total('EUR');
    expect(total, const Money(10000 + 10000, 'EUR')); // 108 $ / 1,08 = 100 €
  });

  test('marquer payée', () async {
    await tx(eur, TxType.expense, 500, '2025-03-01', status: TxStatus.planned);
    final v = (await repo.transactions(const TxFilter())).single;
    expect((await repo.balances())[eur.id], 0);
    await repo.markPaid(v.tx.id);
    expect((await repo.balances())[eur.id], -500);
  });

  test('virement vers le même compte refusé', () async {
    expect(() => repo.addTransfer(from: eur, to: eur, fromAmount: 1, day: '2025-01-01'), throwsArgumentError);
  });

  test('recherche texte, montant, statut', () async {
    await repo.addTransaction(TransactionsCompanion.insert(
        type: TxType.expense, accountId: eur.id, amount: 1290, day: '2025-01-04', note: const Value('Midi boulangerie')));
    await tx(eur, TxType.expense, 50000, '2025-01-05');
    expect((await repo.transactions(const TxFilter(text: 'boulang'))).length, 1);
    expect((await repo.transactions(const TxFilter(minCents: 2000))).length, 1);
    expect((await repo.transactions(const TxFilter(fromDay: '2025-01-05'))).length, 1);
    expect((await repo.transactions(TxFilter(accountIds: {usd.id}))).length, 0);
  });

  test('recherche : % et _ sont cherchés tels quels', () async {
    Future<void> note(String n) => repo.addTransaction(TransactionsCompanion.insert(
        type: TxType.expense, accountId: eur.id, amount: 100, day: '2025-01-04', note: Value(n)));
    await note('remise 10% fidélité');
    await note('remise 10 euros');
    await note('ref_42');
    await note('refX42');
    expect((await repo.transactions(const TxFilter(text: '10%'))).map((v) => v.tx.note), ['remise 10% fidélité']);
    expect((await repo.transactions(const TxFilter(text: 'ref_'))).map((v) => v.tx.note), ['ref_42']);
  });

  test('courbe du solde', () async {
    await tx(eur, TxType.income, 1000, '2025-01-01');
    await tx(eur, TxType.expense, 300, '2025-01-03');
    final curve = await repo.balanceCurve(
        Period(PeriodKind.custom, DateTime(2025, 1, 1), DateTime(2025, 1, 3)), 'EUR');
    expect(curve.map((e) => e.$2).toList(), [1000, 1000, 700]);
  });
}
