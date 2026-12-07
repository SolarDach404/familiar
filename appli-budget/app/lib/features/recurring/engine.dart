import 'package:drift/drift.dart';

import '../../core/period.dart';
import '../../data/db.dart';
import '../../data/repo.dart';

/// Date suivante d'une récurrence. [anchorDay] est le jour voulu du mois
/// (celui de la date de début) : un « tous les 31 » revient au 31 en mars
/// après être passé au 28 en février.
DateTime nextOccurrence(DateTime d, Frequency f, int interval, {int? anchorDay}) {
  final n = interval < 1 ? 1 : interval;
  final want = anchorDay ?? d.day;
  switch (f) {
    case Frequency.day:
      return DateTime(d.year, d.month, d.day + n);
    case Frequency.week:
      return DateTime(d.year, d.month, d.day + 7 * n);
    case Frequency.month:
      // Le 31 devient le dernier jour du mois quand il n'existe pas.
      final target = DateTime(d.year, d.month + n, 1);
      final last = DateTime(target.year, target.month + 1, 0).day;
      return DateTime(target.year, target.month, want > last ? last : want);
    case Frequency.year:
      final last = DateTime(d.year + n, d.month + 1, 0).day;
      return DateTime(d.year + n, d.month, want > last ? last : want);
  }
}

/// Échéances de [rule] entre [from] et [to] inclus (à partir de nextDate).
List<DateTime> occurrences(RecurringRule rule, DateTime from, DateTime to) {
  final out = <DateTime>[];
  var d = dateOnly(rule.nextDate);
  var guard = 0;
  while (!d.isAfter(to) && guard++ < 5000) {
    if (rule.endDate != null && d.isAfter(rule.endDate!)) break;
    if (!d.isBefore(from)) out.add(d);
    d = nextOccurrence(d, rule.frequency, rule.interval, anchorDay: rule.startDate.day);
  }
  return out;
}

/// Traite les échéances passées : mode automatique → opération payée ;
/// mode rappel → opération « prévue » à confirmer. Renvoie le nombre créé.
Future<int> processDueRecurring(AppDatabase db, {DateTime? now}) => db.transaction(() async {
      final today = dateOnly(now ?? DateTime.now());
      final rules = await (db.select(db.recurringRules)..where((r) => r.active.equals(true))).get();
      var created = 0;
      for (final r in rules) {
        var d = dateOnly(r.nextDate);
        var guard = 0;
        while (!d.isAfter(today) && guard++ < 1000) {
          if (r.endDate != null && d.isAfter(r.endDate!)) break;
          await db.into(db.transactions).insert(TransactionsCompanion.insert(
                type: r.type,
                accountId: r.accountId,
                categoryId: Value(r.categoryId),
                amount: r.amount,
                date: d,
                note: Value(r.note),
                status: Value(r.mode == RecurringMode.auto ? TxStatus.paid : TxStatus.planned),
                recurringId: Value(r.id),
              ));
          created++;
          d = nextOccurrence(d, r.frequency, r.interval, anchorDay: r.startDate.day);
        }
        final ended = r.endDate != null && d.isAfter(r.endDate!);
        await (db.update(db.recurringRules)..where((x) => x.id.equals(r.id)))
            .write(RecurringRulesCompanion(nextDate: Value(d), active: Value(!ended)));
      }
      return created;
    });

/// Prévision du solde total (comptes inclus, devise principale) au jour [until] :
/// solde réel d'aujourd'hui + opérations prévues + récurrences à venir.
Future<int> forecastBalance(Repo repo, DateTime until) async {
  final db = repo.db;
  final today = dateOnly(DateTime.now());
  final end = dateOnly(until);
  final rates = await repo.rateTable();
  final accs = {
    for (final a in await repo.accounts(includeArchived: true))
      // Comme grandTotal : comptes archivés exclus.
      if (a.includeInTotal && !a.archived) a.id: a
  };
  int conv(int accountId, int v) {
    final a = accs[accountId];
    if (a == null) return 0;
    return rates.toMain(v, a.currency) ?? 0;
  }

  final balances = await repo.balances(includeArchived: true);
  var total = 0;
  for (final b in balances) {
    if (accs.containsKey(b.account.id)) total += conv(b.account.id, b.balance);
  }
  final planned = await (db.select(db.transactions)
        ..where((t) => t.status.equalsValue(TxStatus.planned) & t.date.isSmallerThanValue(addDays(end, 1))))
      .get();
  for (final t in planned) {
    total += conv(t.accountId, t.type == TxType.income ? t.amount : -t.amount);
  }
  final rules = await (db.select(db.recurringRules)..where((r) => r.active.equals(true))).get();
  for (final r in rules) {
    final n = occurrences(r, addDays(today, 1), end).length;
    total += n * conv(r.accountId, r.type == TxType.income ? r.amount : -r.amount);
  }
  return total;
}
