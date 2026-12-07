import 'package:drift/drift.dart';

import '../core/dates.dart';
import '../core/money.dart';
import 'category_repository.dart';
import 'database.dart';
import 'repository.dart';

/// Échéances d'une règle récurrente entre [from] et [to] inclus.
List<DateTime> occurrences(RecurringRule r, DateTime from, DateTime to) {
  final start = parseDay(r.startDay);
  final end = r.endDay == null ? to : (parseDay(r.endDay!).isBefore(to) ? parseDay(r.endDay!) : to);
  final out = <DateTime>[];
  final every = r.every < 1 ? 1 : r.every;
  for (var i = 0;; i++) {
    final d = switch (r.frequency) {
      Frequency.day => addDays(start, i * every),
      Frequency.week => addDays(start, 7 * i * every),
      Frequency.month => addMonths(start, i * every),
      Frequency.year => addMonths(start, 12 * i * every),
    };
    if (d.isAfter(end)) break;
    if (!d.isBefore(from)) out.add(d);
    if (i > 100000) break; // garde-fou
  }
  return out;
}

String describeFrequency(RecurringRule r) {
  final n = r.every;
  return switch (r.frequency) {
    Frequency.day => n == 1 ? 'Chaque jour' : 'Tous les $n jours',
    Frequency.week => n == 1 ? 'Chaque semaine' : 'Toutes les $n semaines',
    Frequency.month => n == 1 ? 'Chaque mois' : 'Tous les $n mois',
    Frequency.year => n == 1 ? 'Chaque année' : 'Tous les $n ans',
  };
}

/// Une échéance créée (pour les notifications de rappel).
class DueItem {
  const DueItem(this.rule, this.day, this.txId);
  final RecurringRule rule;
  final DateTime day;
  final int txId;
}

/// Récurrences, opérations prévues, prévision, budgets.
class PlanningRepository {
  PlanningRepository(this.db, this.repo);
  final AppDatabase db;
  final Repository repo;

  Stream<List<RecurringRule>> watchRules() =>
      (db.select(db.recurringRules)..orderBy([(r) => OrderingTerm.asc(r.startDay)])).watch();

  Future<int> addRule(RecurringRulesCompanion r) => db.into(db.recurringRules).insert(r);
  /// Met à jour une règle. Une règle remise en marche après une pause ne rattrape PAS
  /// les échéances de la pause : elle repart d'aujourd'hui.
  Future<void> updateRule(RecurringRule r, {DateTime? now}) async {
    final old = await (db.select(db.recurringRules)..where((x) => x.id.equals(r.id))).getSingleOrNull();
    var next = r;
    if (old != null && !old.enabled && r.enabled) {
      final yesterday = dayKey(addDays(now ?? today(), -1));
      if (r.lastDoneDay == null || r.lastDoneDay!.compareTo(yesterday) < 0) {
        next = r.copyWith(lastDoneDay: Value(yesterday));
      }
    }
    await db.update(db.recurringRules).replace(next);
  }
  Future<void> deleteRule(int id) => (db.delete(db.recurringRules)..where((r) => r.id.equals(id))).go();

  /// Crée les échéances arrivées jusqu'à [now] (inclus) :
  /// - mode automatique : opération payée ;
  /// - mode rappel : opération « prévue » à confirmer (bouton « marquer payée »).
  /// Idempotent grâce à `lastDoneDay`.
  Future<List<DueItem>> materializeDue(DateTime now) => db.transaction(() async {
        final created = <DueItem>[];
        final rules = await (db.select(db.recurringRules)..where((r) => r.enabled.equals(true))).get();
        for (final r in rules) {
          final from = r.lastDoneDay == null ? parseDay(r.startDay) : addDays(parseDay(r.lastDoneDay!), 1);
          final due = occurrences(r, from, DateTime(now.year, now.month, now.day));
          if (due.isEmpty) continue;
          for (final d in due) {
            final id = await repo.addTransaction(TransactionsCompanion.insert(
              type: r.type,
              accountId: r.accountId,
              categoryId: Value(r.categoryId),
              amount: r.amount,
              day: dayKey(d),
              note: Value(r.note),
              status: Value(r.mode == RecurringMode.auto ? TxStatus.paid : TxStatus.planned),
              recurringId: Value(r.id),
            ));
            created.add(DueItem(r, d, id));
          }
          await (db.update(db.recurringRules)..where((x) => x.id.equals(r.id)))
              .write(RecurringRulesCompanion(lastDoneDay: Value(dayKey(due.last))));
        }
        return created;
      });

  /// Solde prévu à la fin du jour [at] : solde réel + opérations prévues jusqu'à [at]
  /// + échéances récurrentes futures pas encore créées. Par compte (devise du compte).
  Future<Map<int, int>> forecastBalances(DateTime at, {DateTime? now}) async {
    final n = now ?? today();
    final real = await repo.balances();
    final out = Map<int, int>.from(real);
    final planned = await repo.transactions(TxFilter(status: TxStatus.planned, toDay: dayKey(at)));
    for (final v in planned) {
      out[v.tx.accountId] = (out[v.tx.accountId] ?? 0) + (v.tx.type == TxType.income ? v.tx.amount : -v.tx.amount);
    }
    final rules = await (db.select(db.recurringRules)..where((r) => r.enabled.equals(true))).get();
    for (final r in rules) {
      var from = r.lastDoneDay == null ? parseDay(r.startDay) : addDays(parseDay(r.lastDoneDay!), 1);
      final tomorrow = addDays(n, 1);
      if (from.isBefore(tomorrow)) from = tomorrow; // les échéances passées sont créées par materializeDue
      final count = occurrences(r, from, at).length;
      out[r.accountId] = (out[r.accountId] ?? 0) + count * (r.type == TxType.income ? r.amount : -r.amount);
    }
    return out;
  }

  /// Total prévu (comptes inclus, devise principale).
  Future<Money> forecastTotal(DateTime at, String mainCurrency, {DateTime? now}) async =>
      repo.total(mainCurrency, balancesById: await forecastBalances(at, now: now));

  // ---------- Budgets ----------
  Future<List<BudgetStatus>> budgetStatus(Period p, String mainCurrency) async {
    final cats = CategoryRepository(db);
    final budgets = await cats.budgets();
    if (budgets.isEmpty) return const [];
    final rates = <String, Rate>{};
    for (final a in await repo.accounts()) {
      if (a.currency != mainCurrency) rates[a.currency] = await repo.rate(a.currency, mainCurrency) ?? Rate.one;
    }
    final spent = await cats.totalsByTopCategory(
      TxType.expense,
      p.startKey,
      p.endKey,
      convert: (c, cur) => cur == mainCurrency ? c : rates[cur]!.apply(c),
    );
    final byId = {for (final c in await cats.all()) c.id: c};
    // Budget d'une sous-catégorie : on compte seulement ses opérations.
    final exact = await cats.totalsByCategory(TxType.expense, p.startKey, p.endKey);
    return [
      for (final e in budgets.entries)
        if (byId[e.key] != null)
          BudgetStatus(
            byId[e.key]!,
            e.value,
            byId[e.key]!.parentId == null ? (spent[e.key] ?? 0) : (exact[e.key] ?? 0),
          ),
    ]..sort((a, b) => b.ratio.compareTo(a.ratio));
  }
}

class BudgetStatus {
  const BudgetStatus(this.category, this.budget, this.spent);
  final Category category;
  final int budget;
  final int spent;

  double get ratio => budget <= 0 ? 0 : spent / budget;

  /// 0 = OK, 1 = alerte (≥ 80 %), 2 = dépassé (≥ 100 %).
  int get level => ratio >= 1 ? 2 : (ratio >= .8 ? 1 : 0);
  int get remaining => budget - spent;
}
