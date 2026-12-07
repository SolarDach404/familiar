import 'package:budget/core/home_widget.dart';
import 'package:budget/core/money.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/repo.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/db.dart';

void main() {
  late AppDatabase db;
  late Repo repo;
  setUp(() {
    db = memoryDb();
    repo = Repo(db);
  });
  tearDown(() => db.close());

  test('widget : aucun compte → rien', () async {
    expect(await widgetContent(repo), isNull);
  });

  test('widget : compte choisi, sinon favori, sinon premier', () async {
    final a = await db.into(db.accounts).insert(AccountsCompanion.insert(name: 'Courant', currency: 'EUR'));
    final b = await db.into(db.accounts).insert(AccountsCompanion.insert(
        name: 'Livret', currency: 'EUR', favorite: const Value(true)));
    await repo.saveTransaction(TransactionsCompanion.insert(
        type: TxType.income, accountId: a, amount: 123456, date: DateTime(2026, 1, 2)));
    expect((await widgetContent(repo))!.title, 'Livret');
    await db.putSetting('widgetAccountId', '$a');
    final c = (await widgetContent(repo))!;
    expect(c.title, 'Courant');
    expect(c.amount, formatMoney(123456, 'EUR'));
    await db.putSetting('widgetAccountId', '999');
    expect((await widgetContent(repo))!.title, 'Livret');
    expect(b, isPositive);
  });
}
