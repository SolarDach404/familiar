import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';

/// Une part du graphique : catégorie principale (sous-catégories incluses) ou compte.
class Slice {
  Slice(this.id, this.label, this.color, this.icon, this.cents, this.count);
  final int? id;
  final String label;
  final int color;
  final String icon;
  int cents;
  int count;
}

/// Statistiques d'une liste d'opérations (payées seulement), en devise principale.
class Stats {
  Stats(this.expense, this.income, this.byCategoryExpense, this.byCategoryIncome, this.byAccount);
  final int expense;
  final int income;
  final List<Slice> byCategoryExpense;
  final List<Slice> byCategoryIncome;
  final List<Slice> byAccount; // dépenses par compte
  int get net => income - expense;
}

/// Libellé des opérations « solde de départ » créées avec un nouveau compte.
const openingBalanceNote = 'Solde de départ';

bool isOpeningBalance(Txn t) => t.categoryId == null && t.note == openingBalanceNote;

/// Regroupe [rows] (payées) par catégorie principale et par compte. [toMain] convertit (centimes, devise).
Stats computeStats(List<TxView> rows, List<Category> categories, int Function(int cents, String currency) toMain) {
  final byId = {for (final c in categories) c.id: c};
  final exp = <int?, Slice>{}, inc = <int?, Slice>{}, acc = <int, Slice>{};
  var e = 0, i = 0;
  for (final v in rows) {
    if (v.tx.status != TxStatus.paid) continue;
    if (isOpeningBalance(v.tx)) continue; // un solde de départ n'est ni un revenu ni une dépense
    final cents = toMain(v.tx.amount, v.account.currency);
    final cat = v.category;
    final top = cat == null ? null : (cat.parentId == null ? cat : (byId[cat.parentId] ?? cat));
    final map = v.tx.type == TxType.expense ? exp : inc;
    final s = map.putIfAbsent(
        top?.id, () => Slice(top?.id, top?.name ?? 'Sans catégorie', top?.color ?? 0xFF9E9E9E, top?.icon ?? 'category', 0, 0));
    s
      ..cents += cents
      ..count += 1;
    if (v.tx.type == TxType.expense) {
      e += cents;
      final a = acc.putIfAbsent(v.account.id, () => Slice(v.account.id, v.account.name, v.account.color, v.account.icon, 0, 0));
      a
        ..cents += cents
        ..count += 1;
    } else {
      i += cents;
    }
  }
  List<Slice> sorted(Map<Object?, Slice> m) => m.values.toList()..sort((a, b) => b.cents.compareTo(a.cents));
  return Stats(e, i, sorted(exp), sorted(inc), sorted(acc));
}

/// Taux vers la devise principale pour chaque devise de compte.
final ratesToMainProvider = FutureProvider<Map<String, Rate>>((ref) async {
  final main = ref.watch(mainCurrencyProvider);
  final accounts = ref.watch(allAccountsProvider).value ?? const <Account>[];
  ref.watch(periodTransactionsProvider); // recalcul quand les taux/opérations changent
  final repo = ref.watch(repositoryProvider);
  final out = <String, Rate>{};
  for (final a in accounts) {
    if (a.currency != main) out[a.currency] = await repo.rate(a.currency, main) ?? Rate.one;
  }
  return out;
});

int Function(int, String) converterFor(String main, Map<String, Rate> rates) =>
    (c, cur) => cur == main ? c : (rates[cur] ?? Rate.one).apply(c);

/// Statistiques de la période affichée.
final periodStatsProvider = Provider<AsyncValue<Stats>>((ref) {
  final rows = ref.watch(periodTransactionsProvider);
  final cats = ref.watch(categoriesProvider);
  final rates = ref.watch(ratesToMainProvider);
  final main = ref.watch(mainCurrencyProvider);
  if (rows.hasError) return AsyncError(rows.error!, rows.stackTrace!);
  final r = rows.value, c = cats.value, x = rates.value;
  if (r == null || c == null || x == null) return const AsyncLoading();
  return AsyncData(computeStats(r, c, converterFor(main, x)));
});

/// Statistiques de la période précédente (comparaison).
final previousStatsProvider = FutureProvider<Stats>((ref) async {
  final p = ref.watch(periodProvider).shift(-1, monthStartDay: ref.watch(monthStartDayProvider));
  final repo = ref.watch(repositoryProvider);
  ref.watch(periodTransactionsProvider);
  final rows = await repo.transactions(TxFilter(fromDay: p.startKey, toDay: p.endKey));
  final cats = await ref.watch(categoryRepositoryProvider).all();
  final rates = await ref.watch(ratesToMainProvider.future);
  return computeStats(rows, cats, converterFor(ref.watch(mainCurrencyProvider), rates));
});

String periodShortLabel(Period p) => switch (p.kind) {
      PeriodKind.day => 'la veille',
      PeriodKind.week => 'la semaine précédente',
      PeriodKind.month => 'le mois précédent',
      PeriodKind.year => "l'année précédente",
      PeriodKind.custom => 'la période précédente',
    };
