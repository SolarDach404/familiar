import 'package:budget/data/database.dart';
import 'package:budget/data/repository.dart';
import 'package:budget/features/sync/tickets.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../data/test_db.dart';

void main() {
  late Repository repo;
  setUp(() {
    final db = memoryDb();
    addTearDown(db.close);
    repo = Repository(db);
  });
  Future<List<Txn>> expenses() => repo.db.select(repo.db.transactions).get();
  Future<int> account(String name, String currency, {bool favorite = false}) =>
      repo.addAccount(AccountsCompanion.insert(name: name, currency: Value(currency), favorite: Value(favorite)));

  test('un ticket mal formé est ignoré, les autres passent', () {
    final tickets = Ticket.readAll('{"tickets":[{"id":"a","day":"2026-12-28","amount":2550,"currency":"EUR","label":"Boulangerie","categoryId":null},'
        '{"id":"b","day":"hier","amount":1,"currency":"EUR"},{"id":"c","day":"2026-12-28","amount":-5,"currency":"EUR"},{"id":"d"},{"id":"e","day":"2026-12-28","amount":1,"currency":"12A"},'
        '{"id":"f","day":"2026-02-31","amount":1,"currency":"EUR"},3]}');
    expect(tickets.map((t) => t.id), ['a']);
    expect(tickets.single.label, 'Boulangerie');
  });

  test('dépense dans le compte favori, une seule fois, catégorie inconnue écartée', () async {
    await account('Livret', 'EUR');
    final courant = await account('Courant', 'EUR', favorite: true);
    const ticket = Ticket(id: 'a', day: '2026-12-28', amount: 2550, currency: 'EUR', label: 'Boulangerie', categoryId: 9999);
    expect(await addTickets(repo, [ticket]), ['a']);
    expect(await addTickets(repo, [ticket]), ['a'], reason: 'le site doit être prévenu de nouveau');
    final tx = (await expenses()).single;
    expect((tx.accountId, tx.amount, tx.type, tx.day, tx.note, tx.categoryId), (courant, 2550, TxType.expense, '2026-12-28', 'Boulangerie', null));
    expect(tx.originalAmount, isNull);
  });

  test('catégorie de dépense gardée, catégorie de revenu refusée', () async {
    await account('Courant', 'EUR');
    final c = repo.db.categories;
    final food = await repo.db.into(c).insert(CategoriesCompanion.insert(name: 'Courses test', type: TxType.expense));
    final pay = await repo.db.into(c).insert(CategoriesCompanion.insert(name: 'Paie test', type: TxType.income));
    await addTickets(repo, [
      Ticket(id: 'a', day: '2026-12-28', amount: 1, currency: 'EUR', categoryId: food),
      Ticket(id: 'b', day: '2026-12-28', amount: 1, currency: 'EUR', categoryId: pay),
    ]);
    expect((await expenses()).map((t) => t.categoryId), [food, null]);
  });

  test('autre devise : compte dans cette devise, sinon conversion, sinon le ticket reste sur le site', () async {
    const ticket = Ticket(id: 'a', day: '2026-12-28', amount: 1000, currency: 'USD');
    expect(await addTickets(repo, [ticket]), isEmpty, reason: 'aucun compte');
    final euro = await account('Courant', 'EUR', favorite: true);
    expect(await addTickets(repo, [ticket]), isEmpty, reason: 'aucun taux');
    await repo.db.customStatement("INSERT INTO rates (from_currency, to_currency, rate_e8) VALUES ('USD', 'EUR', 90000000)");
    expect(await addTickets(repo, [ticket]), ['a']);
    final dollar = await account('Voyage', 'USD');
    expect(await addTickets(repo, [const Ticket(id: 'b', day: '2026-12-28', amount: 500, currency: 'USD')]), ['b']);
    final [first, second] = await expenses();
    expect((first.accountId, first.amount, first.originalAmount, first.originalCurrency), (euro, 900, 1000, 'USD'));
    expect((second.accountId, second.amount, second.originalAmount), (dollar, 500, null));
  });
}
