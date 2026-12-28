/// État de Budget dans le format que lit le site « second cerveau ».
///
/// Le site ne connaît pas le format `.budgetbackup` de cette appli : les noms de tables et de
/// colonnes sont convertis ici. Seul ce qui sert au site part (jamais le code PIN ni la clé d'envoi).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' show sha256;

import '../../core/period.dart';
import '../../data/db.dart';
import '../recurring/engine.dart';

Future<Uint8List> buildSiteExport(AppDatabase db, {DateTime? now}) async {
  final categories = await db.select(db.categories).get();
  final tables = {
    'accounts': [
      for (final a in await db.select(db.accounts).get())
        {
          'id': a.id,
          'name': a.name,
          'currency': a.currency,
          'includeInTotal': a.includeInTotal,
          'archived': a.archived,
          'position': a.position,
        },
    ],
    'categories': [
      for (final c in categories) {'id': c.id, 'name': c.name, 'type': c.type.index, 'parentId': c.parentId},
    ],
    'transactions': [
      for (final t in await db.select(db.transactions).get())
        {
          'id': t.id,
          'type': t.type.index,
          'accountId': t.accountId,
          'categoryId': t.categoryId,
          'amount': t.amount,
          'day': isoDate(t.date),
          'note': t.note,
          'status': t.status.index,
        },
    ],
    'transfers': [
      for (final t in await db.select(db.transfers).get())
        {
          'id': t.id,
          'fromAccountId': t.fromAccountId,
          'toAccountId': t.toAccountId,
          'fromAmount': t.fromAmount,
          'toAmount': t.toAmount,
          'day': isoDate(t.date),
          'note': t.note,
        },
    ],
    'budgets': [
      for (final c in categories)
        if (!c.archived && (c.monthlyBudget ?? 0) > 0) {'categoryId': c.id, 'amount': c.monthlyBudget},
    ],
    'recurring_rules': [
      for (final r in await db.select(db.recurringRules).get())
        {
          'type': r.type.index,
          'accountId': r.accountId,
          'categoryId': r.categoryId,
          'amount': r.amount,
          'note': r.note,
          'frequency': r.frequency.index,
          'every': r.interval,
          'startDay': isoDate(_siteStart(r)),
          'endDay': r.endDate == null ? null : isoDate(r.endDate!),
          // Tout ce qui précède la prochaine échéance est déjà une opération.
          'lastDoneDay': isoDate(addDays(r.nextDate, -1)),
          'enabled': r.active,
        },
    ],
    'settings': [
      for (final key in const ['mainCurrency', 'monthStartDay'])
        if (await db.getSetting(key) case final value?) {'key': key, 'value': value},
    ],
  };
  final data = utf8.encode(jsonEncode({'tables': tables}));
  final manifest = {
    'format': 'budgetbackup',
    'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'sha256': sha256.convert(data).toString(),
    'encrypted': false,
  };
  return ZipEncoder().encodeBytes(Archive()
    ..addFile(ArchiveFile.bytes('data.json', data))
    ..addFile(ArchiveFile.string('manifest.json', jsonEncode(manifest))));
}

/// Le site recompte les échéances depuis le début. La date de début garde le jour voulu
/// (« tous les 31 »), sauf si la fréquence a changé depuis : on repart alors de la prochaine.
DateTime _siteStart(RecurringRule r) {
  final next = dateOnly(r.nextDate);
  var d = dateOnly(r.startDate);
  for (var i = 0; i < 5000 && d.isBefore(next); i++) {
    d = nextOccurrence(d, r.frequency, r.interval, anchorDay: r.startDate.day);
  }
  return d == next ? dateOnly(r.startDate) : next;
}
