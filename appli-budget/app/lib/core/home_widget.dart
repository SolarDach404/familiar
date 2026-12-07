import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/services.dart';

import '../data/db.dart';
import '../data/repo.dart';
import 'money.dart';

/// Widget d'écran d'accueil Android : solde actuel du compte choisi
/// (réglage `widgetAccountId`, sinon le premier compte favori, sinon le
/// premier compte). Tout reste sur le téléphone : l'appli écrit le texte
/// à afficher, le widget le lit.
const _channel = MethodChannel('budget/widget');

/// Ce que le widget affiche. Null s'il n'y a aucun compte.
Future<({String title, String amount})?> widgetContent(Repo repo) async {
  final list = await repo.balances();
  if (list.isEmpty) return null;
  final wanted = int.tryParse(await repo.db.getSetting('widgetAccountId') ?? '');
  final b = list.where((b) => b.account.id == wanted).firstOrNull ??
      list.where((b) => b.account.favorite).firstOrNull ??
      list.first;
  return (title: b.account.name, amount: formatMoney(b.balance, b.account.currency));
}

Future<void> updateHomeWidget(Repo repo) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    final c = await widgetContent(repo);
    await _channel.invokeMethod('updateWidget', {
      'title': c?.title ?? 'Budget',
      'amount': c?.amount ?? 'Aucun compte',
    });
  } on MissingPluginException {
    // Tests.
  } catch (e) {
    debugPrint('Widget : $e');
  }
}

/// Met le widget à jour à chaque changement de compte, d'opération,
/// de virement ou de réglage (regroupé : une mise à jour par seconde max).
StreamSubscription<void> watchHomeWidget(AppDatabase db) {
  final repo = Repo(db);
  Timer? t;
  unawaited(updateHomeWidget(repo));
  return db
      .tableUpdates(TableUpdateQuery.onAllTables(
          [db.accounts, db.transactions, db.transfers, db.settings]))
      .listen((_) {
    t?.cancel();
    t = Timer(const Duration(seconds: 1), () => updateHomeWidget(repo));
  });
}
