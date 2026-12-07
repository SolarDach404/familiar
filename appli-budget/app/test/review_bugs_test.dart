import 'package:budget/core/money.dart';
import 'package:budget/core/period.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:budget/features/recurring/engine.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

// Bugs trouvés pendant la relecture du 2026-12-07.
// Lancer aussi avec TZ=Europe/Paris pour couvrir le passage à l'heure d'été.
void main() {
  test('Period.days compte les jours même au changement d\'heure', () {
    final p = Period.range(DateTime(2026, 3, 1), DateTime(2026, 3, 31));
    expect(p.days, 31);
    final w = Period.range(DateTime(2026, 3, 23), DateTime(2026, 3, 29));
    expect(w.days, 7);
    final next = w.shift(1);
    expect(next.start, DateTime(2026, 3, 30));
    expect(next.days, 7);
    // Le jour du passage à l'heure d'été finit bien à minuit le lendemain.
    expect(Period.range(DateTime(2026, 3, 29), DateTime(2026, 3, 29)).end,
        DateTime(2026, 3, 30));
  });

  test('parseCents : montant trop grand → null, pas de plantage', () {
    expect(parseCents('99999999999999999999999'), isNull);
    expect(parseCents('12,50'), 1250);
  });

  group('base', () {
    late AppDatabase db;
    late Repo repo;
    setUp(() {
      db = memoryDb();
      repo = Repo(db);
    });
    tearDown(() => db.close());

    test('updateCategory refuse un parent de type différent', () async {
      final inc = await repo.createCategory(name: 'Salaire', type: TxType.income);
      final exp = await repo.createCategory(name: 'Courses', type: TxType.expense);
      await expectLater(repo.updateCategory(exp, CategoriesCompanion(parentId: Value(inc))),
          throwsArgumentError);
    });

    test('prévision : compte archivé exclu comme dans le total', () async {
      final a = await db.into(db.accounts).insert(AccountsCompanion.insert(
          name: 'Vieux', currency: 'EUR', archived: const Value(true)));
      await repo.saveTransaction(TransactionsCompanion.insert(
          type: TxType.income, accountId: a, amount: 10000, date: DateTime(2026, 1, 1)));
      final (total, _) = await repo.grandTotal(await repo.balances(includeArchived: true));
      expect(total, 0);
      expect(await forecastBalance(repo, DateTime.now()), total);
    });
  });
}
