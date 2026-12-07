import 'package:budget/core/calc.dart';
import 'package:budget/core/money.dart';
import 'package:budget/core/period.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  group('Money', () {
    test('format français', () {
      expect(formatMoney(1234567, 'EUR'), '12 345,67 €');
      expect(formatMoney(-1186, 'EUR'), '−11,86 €');
      expect(formatMoney(2150, 'EUR', showSign: true), '+21,50 €');
      expect(formatMoney(5, 'USD'), '0,05 \$');
    });
    test('saisie', () {
      expect(parseCents('12,5'), 1250);
      expect(parseCents('12.50'), 1250);
      expect(parseCents('1 234,56'), 123456);
      expect(parseCents('1.234,56'), 123456);
      expect(parseCents('-3'), -300);
      expect(parseCents(''), isNull);
      expect(parseCents('abc'), isNull);
    });
    test('arrondi : demi-centime vers le haut', () {
      expect(roundHalfUp(5, 10), 1);
      expect(roundHalfUp(4, 10), 0);
      expect(roundHalfUp(-5, 10), -1);
      expect(convertCents(1000, 1080000), 1080);
      expect(convertCents(1, 1500000), 2, reason: '1,5 centime → 2');
    });
  });

  group('Calculatrice', () {
    test('opérations et priorités', () {
      expect(evaluateCents('12,50+7,50'), 2000);
      expect(evaluateCents('10−2,5'), 750);
      expect(evaluateCents('2+3×4'), 1400);
      expect(evaluateCents('10÷4'), 250);
      expect(evaluateCents('10÷3'), 333);
      expect(evaluateCents('10÷0'), isNull);
      expect(evaluateCents('5+'), 500, reason: 'opérateur final ignoré');
      expect(evaluateCents('×5'), isNull);
    });
  });

  group('Périodes', () {
    test('mois personnalisé (jour de paie)', () {
      final p = Period.containing(PeriodKind.month, DateTime(2026, 3, 10),
          monthStartDay: 25);
      expect(p.start, DateTime(2026, 2, 25));
      expect(p.end, DateTime(2026, 3, 25));
      expect(p.shift(1).start, DateTime(2026, 3, 25));
    });
    test('mois futurs et semaines', () {
      final m = Period.containing(PeriodKind.month, DateTime(2026, 12, 7));
      expect(m.shift(2).start, DateTime(2027, 2, 1));
      expect(m.label, 'Décembre 2026');
      final w = Period.containing(PeriodKind.week, DateTime(2026, 12, 9));
      expect(w.start, DateTime(2026, 12, 7));
      expect(w.days, 7);
    });
  });

  test('taux : direct, inverse, via la devise principale', () {
    Rate r(String f, String t, int m) => Rate(
        fromCurrency: f, toCurrency: t, rateMicros: m, updated: DateTime(2026), manual: true);
    final rt = RateTable('EUR', [r('EUR', 'USD', 1080000), r('GBP', 'EUR', 1170000)]);
    expect(rt.toMain(1080, 'USD'), 1000);
    expect(rt.toMain(1000, 'GBP'), 1170);
    expect(rt.rate('USD', 'GBP'), isNotNull);
    expect(rt.toMain(100, 'JPY'), isNull);
  });
}
