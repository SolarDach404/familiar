import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:budget/features/import_csv/csv_parser.dart';
import 'package:budget/features/recurring/engine.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

void main() {
  group('récurrences', () {
    test('mensuelle le 31 : retombe au 31 après février', () {
      var d = DateTime(2026, 1, 31);
      final got = <DateTime>[];
      for (var i = 0; i < 3; i++) {
        d = nextOccurrence(d, Frequency.month, 1, anchorDay: 31);
        got.add(d);
      }
      expect(got, [DateTime(2026, 2, 28), DateTime(2026, 3, 31), DateTime(2026, 4, 30)]);
    });

    test('annuelle le 29 février', () {
      expect(nextOccurrence(DateTime(2028, 2, 29), Frequency.year, 1), DateTime(2029, 2, 28));
      expect(nextOccurrence(DateTime(2029, 2, 28), Frequency.year, 3, anchorDay: 29), DateTime(2032, 2, 29));
    });

    test('hebdomadaire toutes les 2 semaines', () {
      expect(nextOccurrence(DateTime(2026, 12, 28), Frequency.week, 2), DateTime(2027, 1, 11));
    });

    test('traitement : auto = payée, rappel = prévue, fin respectée', () async {
      final db = memoryDb();
      addTearDown(db.close);
      final acc = await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'A', currency: 'EUR'));
      await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
          type: TxType.expense, accountId: acc, amount: 1000, frequency: Frequency.month,
          startDate: DateTime(2026, 9, 5), nextDate: DateTime(2026, 9, 5), mode: RecurringMode.auto));
      await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
          type: TxType.income, accountId: acc, amount: 500, frequency: Frequency.week,
          startDate: DateTime(2026, 11, 20), nextDate: DateTime(2026, 11, 20), endDate: Value(DateTime(2026, 11, 30)),
          mode: RecurringMode.remind));
      final n = await processDueRecurring(db, now: DateTime(2026, 12, 7, 10));
      // 5/9, 5/10, 5/11, 5/12 + 20/11, 27/11
      expect(n, 6);
      final txs = await db.select(db.transactions).get();
      expect(txs.where((t) => t.status == TxStatus.paid).length, 4);
      expect(txs.where((t) => t.status == TxStatus.planned).length, 2);
      final rules = await db.select(db.recurringRules).get();
      expect(rules[0].nextDate, DateTime(2027, 1, 5));
      expect(rules[1].active, isFalse);
      // Relancer ne crée rien de plus.
      expect(await processDueRecurring(db, now: DateTime(2026, 12, 7, 10)), 0);
    });

    test('prévision du solde', () async {
      final db = memoryDb();
      addTearDown(db.close);
      await db.putSetting('mainCurrency', 'EUR');
      final acc = await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'A', currency: 'EUR'));
      final today = DateTime.now();
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: TxType.income, accountId: acc, amount: 10000, date: today));
      await db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: TxType.expense, accountId: acc, amount: 2000, date: today.add(const Duration(days: 3)),
          status: const Value(TxStatus.planned)));
      final start = DateTime(today.year, today.month, today.day + 1);
      await db.into(db.recurringRules).insert(RecurringRulesCompanion.insert(
          type: TxType.expense, accountId: acc, amount: 100, frequency: Frequency.day,
          startDate: start, nextDate: start, mode: RecurringMode.auto));
      final f = await forecastBalance(Repo(db), today.add(const Duration(days: 10)));
      // 100,00 − 20,00 − 10 × 1,00
      expect(f, 10000 - 2000 - 1000);
    });
  });

  group('CSV', () {
    test('séparateur, guillemets et lignes vides', () {
      const text = 'date;montant;note\n2026-12-01;"-12,50";"Courses; marché"\n\n2026-12-02;3,00;"dit ""oui"""\n';
      expect(detectSeparator(text), ';');
      final rows = parseCsv(text);
      expect(rows.length, 3);
      expect(rows[1], ['2026-12-01', '-12,50', 'Courses; marché']);
      expect(rows[2][2], 'dit "oui"');
    });

    test('formats de date devinés', () {
      expect(guessDateFormat(['2026-12-01', '2026-01-31']), DateFormatGuess.ymd);
      expect(guessDateFormat(['31/12/2026', '01/02/2026']), DateFormatGuess.dmy);
      expect(guessDateFormat(['12/31/2026']), DateFormatGuess.mdy);
      expect(parseDateWith('31/02/2026', DateFormatGuess.dmy), isNull);
    });

    test('montants', () {
      expect(guessDecimalComma(['12,50', '3,00']), isTrue);
      expect(guessDecimalComma(['12.50', '1,234.00']), isFalse);
      expect(parseAmount('1 234,56 €', decimalComma: true), 123456);
      expect(parseAmount('1,234.56', decimalComma: false), 123456);
      expect(parseAmount('-12,5', decimalComma: true), -1250);
    });
  });
}
