import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/features/reports/stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('regroupe par catégorie principale, ignore les prévues, convertit', () {
    const eur = Account(id: 1, name: 'C', icon: 'w', color: 0, currency: 'EUR', includeInTotal: true,
        archived: false, favorite: false, position: 0, note: '');
    const usd = Account(id: 2, name: 'U', icon: 'w', color: 0, currency: 'USD', includeInTotal: true,
        archived: false, favorite: false, position: 0, note: '');
    const food = Category(id: 1, name: 'Nourriture', type: TxType.expense, icon: 'x', color: 1, archived: false, position: 0, useCount: 0);
    const resto = Category(id: 2, name: 'Resto', type: TxType.expense, icon: 'x', color: 1, parentId: 1, archived: false, position: 0, useCount: 0);
    final now = DateTime(2025);
    Txn t(int id, TxType ty, int a, int acc, int? cat, {TxStatus s = TxStatus.paid}) => Txn(
        id: id, type: ty, accountId: acc, categoryId: cat, amount: a, day: '2025-01-01', note: '', status: s, created: now, modified: now);
    final rows = [
      TxView(t(1, TxType.expense, 1000, 1, 1), eur, food),
      TxView(t(2, TxType.expense, 2000, 1, 2), eur, resto),
      TxView(t(3, TxType.expense, 1080, 2, null), usd, null),
      TxView(t(4, TxType.expense, 5000, 1, 1, s: TxStatus.planned), eur, food),
      TxView(t(5, TxType.income, 9000, 1, null), eur, null),
    ];
    final s = computeStats(rows, [food, resto], (c, cur) => cur == 'USD' ? c * 100 ~/ 108 : c);
    expect(s.expense, 4000);
    expect(s.income, 9000);
    expect(s.byCategoryExpense.first.label, 'Nourriture');
    expect(s.byCategoryExpense.first.cents, 3000);
    expect(s.byCategoryExpense.last.label, 'Sans catégorie');
    expect(s.byAccount.length, 2);
  });

  test('le « Solde de départ » n\'est ni un revenu ni une dépense', () {
    const eur = Account(id: 1, name: 'C', icon: 'w', color: 0, currency: 'EUR', includeInTotal: true,
        archived: false, favorite: false, position: 0, note: '');
    final now = DateTime(2025);
    final tx = Txn(id: 1, type: TxType.income, accountId: 1, amount: 50000, day: '2025-01-01', note: openingBalanceNote,
        status: TxStatus.paid, created: now, modified: now);
    final s = computeStats([TxView(tx, eur, null)], const [], (c, _) => c);
    expect(s.income, 0);
    expect(s.byCategoryIncome, isEmpty);
  });
}
