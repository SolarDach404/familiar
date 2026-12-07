import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/planning.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../theme/familiar_theme.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/period_bar.dart';
import '../common/widgets.dart';
import '../reports/stats.dart';

final _totalProvider = FutureProvider<Money>((ref) async {
  final bals = ref.watch(balancesProvider).value;
  ref.watch(accountsProvider);
  return ref.watch(repositoryProvider).total(ref.watch(mainCurrencyProvider), balancesById: bals);
});

final _plannedProvider = StreamProvider<List<TxView>>((ref) {
  final until = dayKey(addDays(today(), 31));
  return ref.watch(repositoryProvider).watchTransactions(TxFilter(status: TxStatus.planned, toDay: until));
});

final _budgetStatusProvider = FutureProvider<List<BudgetStatus>>((ref) async {
  ref.watch(periodTransactionsProvider);
  ref.watch(budgetsProvider);
  final p = Period.around(PeriodKind.month, DateTime.now(), monthStartDay: ref.watch(monthStartDayProvider));
  return ref.watch(planningProvider).budgetStatus(p, ref.watch(mainCurrencyProvider));
});

/// Accueil : solde, anneau par catégorie, période glissable, opérations prévues, budgets.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  TxType _type = TxType.expense;

  @override
  Widget build(BuildContext context) {
    final main = ref.watch(mainCurrencyProvider);
    final total = ref.watch(_totalProvider);
    final stats = ref.watch(periodStatsProvider);
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final balances = ref.watch(balancesProvider).value ?? const <int, int>{};
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        GlassCard(
          onTap: () => context.push('/accounts'),
          semanticLabel: 'Solde total, ouvrir les comptes',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Solde total', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            MoneyText(total.value ?? Money.zero(main), style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (accounts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 14, runSpacing: 4, children: [
                for (final a in accounts.take(4))
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${a.name} ', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                      TextSpan(text: format(Money(balances[a.id] ?? 0, a.currency)), style: context.familiar.money()),
                    ]),
                    style: t.textTheme.bodySmall,
                  ),
              ]),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        const PeriodBar(),
        GlassCard(
          child: stats.when(
            loading: () => const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('Erreur : $e'),
            data: (s) => _ring(context, s, main),
          ),
        ),
        _planned(context),
        _budgets(context),
      ],
    );
  }

  Widget _ring(BuildContext context, Stats s, String main) {
    final t = Theme.of(context);
    final slices = _type == TxType.expense ? s.byCategoryExpense : s.byCategoryIncome;
    final sum = _type == TxType.expense ? s.expense : s.income;
    return Column(children: [
      SegmentedButton<TxType>(
        segments: const [
          ButtonSegment(value: TxType.expense, label: Text('Dépenses')),
          ButtonSegment(value: TxType.income, label: Text('Revenus')),
        ],
        selected: {_type},
        onSelectionChanged: (v) => setState(() => _type = v.first),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 210,
        child: Stack(alignment: Alignment.center, children: [
          Semantics(
            label: 'Graphique en anneau : ${slices.map((e) => '${e.label} ${format(Money(e.cents, main))}').join(', ')}',
            child: PieChart(PieChartData(
              centerSpaceRadius: 72,
              sectionsSpace: 2,
              startDegreeOffset: -90,
              sections: slices.isEmpty
                  ? [PieChartSectionData(value: 1, color: t.colorScheme.onSurface.withValues(alpha: .1), radius: 22, showTitle: false)]
                  : [
                      for (final e in slices)
                        PieChartSectionData(value: e.cents.toDouble(), color: categoryColor(context, e.color), radius: 22, showTitle: false),
                    ],
            )),
          ),
          ExcludeSemantics(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_type == TxType.expense ? 'Dépensé' : 'Reçu', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              MoneyText(Money(sum, main), style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text('Solde ${format(Money(s.net, main), signed: true)}',
                  style: context.familiar.money(t.textTheme.bodySmall!).copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 8),
      if (slices.isEmpty) const Text('Aucune opération sur cette période'),
      for (final e in slices.take(8))
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: CategoryAvatar(iconKey: e.icon, color: e.color, size: 34),
          title: Text(e.label),
          subtitle: Text('${e.count} opération${e.count > 1 ? 's' : ''} · ${sum == 0 ? 0 : (e.cents * 100 / sum).round()} %'),
          trailing: MoneyText(Money(e.cents, main)),
          onTap: () => context.push('/transactions?category=${e.id ?? 0}'),
        ),
    ]);
  }

  Widget _planned(BuildContext context) {
    final list = ref.watch(_plannedProvider).value ?? const <TxView>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Prévues / à confirmer'),
      GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Column(children: [
          for (final v in list.reversed.take(6))
            ListTile(
              leading: CategoryAvatar(category: v.category, size: 34),
              title: Text(v.category?.name ?? (v.tx.note.isEmpty ? 'Sans catégorie' : v.tx.note)),
              subtitle: Text(
                '${shortDate(parseDay(v.tx.day))}${parseDay(v.tx.day).isBefore(today()) ? ' · en retard' : ''}',
                style: TextStyle(color: parseDay(v.tx.day).isBefore(today()) ? t.colorScheme.error : null),
              ),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                MoneyText(Money(v.tx.type == TxType.expense ? -v.tx.amount : v.tx.amount, v.account.currency), colored: true),
                IconButton(
                  tooltip: 'Marquer payée',
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  onPressed: () => ref.read(repositoryProvider).markPaid(v.tx.id),
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }

  Widget _budgets(BuildContext context) {
    final list = ref.watch(_budgetStatusProvider).value ?? const <BudgetStatus>[];
    if (list.isEmpty) return const SizedBox.shrink();
    final main = ref.watch(mainCurrencyProvider);
    final t = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle('Budgets du mois',
          trailing: TextButton(onPressed: () => context.push('/budgets'), child: const Text('Tout voir'))),
      GlassCard(
        child: Column(children: [
          for (final b in list.take(4))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(b.category.name)),
                  Text('${format(Money(b.spent, main))} / ${format(Money(b.budget, main))}', style: context.familiar.money()),
                ]),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: b.ratio.clamp(0, 1),
                  color: b.level == 2 ? t.colorScheme.error : (b.level == 1 ? t.colorScheme.tertiary : t.colorScheme.primary),
                  semanticsLabel: 'Budget ${b.category.name}',
                  semanticsValue: '${(b.ratio * 100).round()} %',
                ),
              ]),
            ),
        ]),
      ),
    ]);
  }
}
