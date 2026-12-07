import 'package:budget/core/calc.dart';
import 'package:budget/core/dates.dart';
import 'package:budget/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money', () {
    test('addition et devise', () {
      expect(const Money(150, 'EUR') + const Money(250, 'EUR'), const Money(400, 'EUR'));
      expect(() => const Money(1, 'EUR') + const Money(1, 'USD'), throwsArgumentError);
    });
    test('format français', () {
      expect(format(const Money(123456, 'EUR')).replaceAll(RegExp(r'[  ]'), ' '), '1 234,56 €');
      expect(format(const Money(-1186, 'EUR')).replaceAll(RegExp(r'[  ]'), ' '), '−11,86 €');
    });
    test('parseCents', () {
      expect(parseCents('12,5'), 1250);
      expect(parseCents('12.50'), 1250);
      expect(parseCents('1 234,56'), 123456);
      expect(parseCents('1.234,56'), 123456);
      expect(parseCents('0,07'), 7);
      expect(parseCents('-3'), -300);
      expect(() => parseCents('abc'), throwsFormatException);
    });
    test('taux et arrondi demi-centime vers le haut', () {
      expect(Rate.parse('1.08').apply(10000), 10800);
      expect(Rate.parse('0.5').apply(1), 1); // 0,5 centime → 1
      expect(Rate.parse('0.5').apply(-1), 0); // −0,5 → 0 (vers le haut)
      expect(Rate.parse('0.333333').apply(100), 33);
      expect(Rate.parse('1,0825').toString(), '1.0825');
      expect(roundDiv(BigInt.from(-25), BigInt.from(10)), -2);
      expect(roundDiv(BigInt.from(25), BigInt.from(10)), 3);
      expect(roundDiv(BigInt.from(-26), BigInt.from(10)), -3);
      expect(const Money(10000, 'EUR').convert('USD', Rate.parse('1.08')), const Money(10800, 'USD'));
    });
  });

  group('Calculatrice', () {
    test('opérations', () {
      expect(evalCents('12,50+3'), 1550);
      expect(evalCents('10−2,5'), 750);
      expect(evalCents('2+3×4'), 1400);
      expect(evalCents('10÷3'), 333);
      expect(evalCents('20÷3'), 667);
      expect(evalCents('12+'), 1200);
      expect(evalCents(''), 0);
      expect(() => evalCents('5÷0'), throwsFormatException);
    });
  });

  group('Périodes', () {
    test('mois civil et mois de paie', () {
      final m = Period.around(PeriodKind.month, DateTime(2025, 2, 10));
      expect(m.startKey, '2025-02-01');
      expect(m.endKey, '2025-02-28');
      final pay = Period.around(PeriodKind.month, DateTime(2025, 2, 10), monthStartDay: 25);
      expect(pay.startKey, '2025-01-25');
      expect(pay.endKey, '2025-02-24');
      final pay2 = Period.around(PeriodKind.month, DateTime(2025, 2, 26), monthStartDay: 25);
      expect(pay2.startKey, '2025-02-25');
      expect(pay2.endKey, '2025-03-24');
      expect(pay2.shift(1, monthStartDay: 25).startKey, '2025-03-25');
      expect(pay2.shift(-1, monthStartDay: 25).startKey, '2025-01-25');
    });
    test('jour de paie le 31', () {
      final p = Period.around(PeriodKind.month, DateTime(2025, 3, 5), monthStartDay: 31);
      expect(p.startKey, '2025-02-28');
      expect(p.endKey, '2025-03-30');
    });
    test('semaine (lundi) et futur', () {
      final w = Period.around(PeriodKind.week, DateTime(2025, 1, 8)); // mercredi
      expect(w.startKey, '2025-01-06');
      expect(w.endKey, '2025-01-12');
      final m = Period.around(PeriodKind.month, DateTime(2025, 12, 3)).shift(2);
      expect(m.startKey, '2026-02-01');
    });
  });
}
