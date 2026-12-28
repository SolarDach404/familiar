/// Tickets de caisse photographiés sur le site « second cerveau », ajoutés ici en dépenses.
library;

import 'dart:convert';

import 'package:drift/drift.dart' show BooleanExpressionOperators, Value;

import '../../core/money.dart';
import '../../data/db.dart';
import '../../data/repo.dart';

final _currency = RegExp(r'^[A-Z]{3}$');

/// Dart accepte le 31 février et le décale en mars : la date relue doit rester la même.
bool _isRealDay(String day) => DateTime.tryParse('${day}T00:00:00Z')?.toIso8601String().substring(0, 10) == day;

class Ticket {
  const Ticket({required this.id, required this.day, required this.amount, required this.currency, this.label = '', this.categoryId});
  final String id;

  /// Jour `YYYY-MM-DD`.
  final String day;

  /// Centimes, positif.
  final int amount;
  final String currency;
  final String label;
  final int? categoryId;

  /// Un ticket mal formé est laissé de côté sans bloquer les autres.
  static List<Ticket> readAll(String json) => [
        for (final t in ((jsonDecode(json) as Map<String, dynamic>)['tickets'] as List).whereType<Map<String, dynamic>>())
          if (t
              case {
                'id': final String id,
                'day': final String day,
                'amount': final int amount,
                'currency': final String currency,
              } when id.isNotEmpty && amount > 0 && _currency.hasMatch(currency) && _isRealDay(day))
            Ticket(
              id: id,
              day: day,
              amount: amount,
              currency: currency,
              label: t['label'] is String ? t['label'] as String : '',
              categoryId: t['categoryId'] is int ? t['categoryId'] as int : null,
            ),
      ];
}

/// Crée une dépense par ticket et renvoie les identifiants enregistrés, à annoncer au site.
///
/// Un ticket déjà ajouté n'est pas recréé. Sans compte ou sans taux de change, il reste sur le site.
Future<List<String>> addTickets(Repo repo, List<Ticket> tickets) async {
  final db = repo.db;
  final added = <String>[];
  for (final t in tickets) {
    final done = await db.transaction(() async {
      final uid = 'ticket:${t.id}';
      if (await (db.select(db.transactions)..where((x) => x.legacyUid.equals(uid))).getSingleOrNull() != null) return true;

      final accounts = await repo.accounts();
      if (accounts.isEmpty) return false;
      final favorite = accounts.where((a) => a.favorite).firstOrNull ?? accounts.first;
      final account =
          favorite.currency == t.currency ? favorite : accounts.where((a) => a.currency == t.currency).firstOrNull ?? favorite;
      final rate = (await repo.rateTable()).rate(t.currency, account.currency);
      if (rate == null) return false;
      final amount = convertCents(t.amount, rate);
      if (amount <= 0) return false;
      final converted = account.currency != t.currency;

      final category = t.categoryId == null
          ? null
          : await (db.select(db.categories)
                ..where((c) => c.id.equals(t.categoryId!) & c.type.equalsValue(TxType.expense)))
              .getSingleOrNull();
      await repo.saveTransaction(TransactionsCompanion.insert(
        type: TxType.expense,
        accountId: account.id,
        categoryId: Value(category?.id),
        amount: amount,
        originalAmount: Value(converted ? t.amount : null),
        originalCurrency: Value(converted ? t.currency : null),
        date: DateTime.parse(t.day),
        note: Value(t.label),
        legacyUid: Value(uid),
      ));
      return true;
    });
    if (done) added.add(t.id);
  }
  return added;
}
