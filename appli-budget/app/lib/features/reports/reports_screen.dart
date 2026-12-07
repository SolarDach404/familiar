import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/providers.dart';
import '../../theme/familiar_theme.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/period_bar.dart';
import '../common/widgets.dart';
import 'stats.dart';

final _curveProvider = FutureProvider<List<(DateTime, int)>>((ref) async {
  ref.watch(periodTransactionsProvider);
  ref.watch(balancesProvider);
  final p = ref.watch(periodProvider);
  if (p.days > 800) return const [];
  return ref.watch(repositoryProvider).balanceCurve(p, ref.watch(mainCurrencyProvider));
});

enum _Group { category, account }

enum _Sort { amount, name }

/// Rapports : période (jour → année, libre), par catégorie ou par compte, tri, courbe du solde,
/// comparaison avec la période précédente.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  _Group _group = _Group.category;
  _Sort _sort = _Sort.amount;
  bool _income = false;

  @override
  Widget build(BuildContext context) {
    final main = ref.watch(mainCurrencyProvider);
    final stats = ref.watch(periodStatsProvider);
    final prev = ref.watch(previousStatsProvider).value;
    final period = ref.watch(periodProvider);
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 96), children: [
      const PeriodBar(),
      stats.when(
        loading: () => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),
        error: (e, _) => Text('Erreur : $e'),
        data: (s) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GlassCard(
            child: Column(children: [
              Row(children: [
                _kpi(context, 'Revenus', Money(s.income, main), prev == null ? null : s.income - prev.income, goodUp: true),
                _kpi(context, 'Dépenses', Money(s.expense, main), prev == null ? null : s.expense - prev.expense, goodUp: false),
                _kpi(context, 'Solde', Money(s.net, main), prev == null ? null : s.net - prev.net, goodUp: true),
              ]),
              if (prev != null) ...[
                const SizedBox(height: 8),
                Text('Écarts par rapport à ${periodShortLabel(period)}',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ],
            ]),
          ),
          const SectionTitle('Courbe du solde'),
          GlassCard(child: SizedBox(height: 180, child: _curve(context, main))),
          if (prev != null) ...[
            const SectionTitle('Comparaison'),
            GlassCard(child: SizedBox(height: 160, child: _compare(context, s, prev))),
          ],
          SectionTitle('Détail', trailing: PopupMenuButton<_Sort>(
            tooltip: 'Trier',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: _Sort.amount, child: Text('Trier par montant')),
              PopupMenuItem(value: _Sort.name, child: Text('Trier par nom')),
            ],
          )),
          Wrap(spacing: 8, runSpacing: 8, children: [
            SegmentedButton<_Group>(
              segments: const [
                ButtonSegment(value: _Group.category, label: Text('Catégories')),
                ButtonSegment(value: _Group.account, label: Text('Comptes')),
              ],
              selected: {_group},
              onSelectionChanged: (v) => setState(() => _group = v.first),
            ),
            if (_group == _Group.category)
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Dépenses')),
                  ButtonSegment(value: true, label: Text('Revenus')),
                ],
                selected: {_income},
                onSelectionChanged: (v) => setState(() => _income = v.first),
              ),
          ]),
          const SizedBox(height: 8),
          _detail(context, s, main),
        ]),
      ),
    ]);
  }

  Widget _kpi(BuildContext context, String label, Money m, int? delta, {required bool goodUp}) {
    final t = Theme.of(context);
    final ext = context.familiar;
    return Expanded(
      child: Column(children: [
        Text(label, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        FittedBox(child: MoneyText(m, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        if (delta != null)
          FittedBox(
            child: Text(
              format(Money(delta, m.currency), signed: true),
              style: ext.money(t.textTheme.bodySmall!).copyWith(
                  color: delta == 0 ? t.colorScheme.onSurfaceVariant : ((delta > 0) == goodUp ? ext.positive : ext.negative)),
            ),
          ),
      ]),
    );
  }

  Widget _curve(BuildContext context, String main) {
    final data = ref.watch(_curveProvider).value ?? const [];
    final t = Theme.of(context);
    if (data.isEmpty) return const Center(child: Text('Période trop longue ou vide'));
    final spots = [for (var i = 0; i < data.length; i++) FlSpot(i.toDouble(), data[i].$2 / 100)];
    final last = data.last.$2;
    return Semantics(
      label: 'Courbe du solde, de ${format(Money(data.first.$2, main))} à ${format(Money(last, main))}',
      child: LineChart(LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => t.colorScheme.surface,
            getTooltipItems: (s) => [
              for (final x in s)
                LineTooltipItem('${shortDate(data[x.x.toInt()].$1)}\n${format(Money(data[x.x.toInt()].$2, main))}',
                    TextStyle(color: t.colorScheme.onSurface)),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            preventCurveOverShooting: true,
            color: t.colorScheme.primary,
            barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: t.colorScheme.primary.withValues(alpha: .15)),
          ),
        ],
      )),
    );
  }

  Widget _compare(BuildContext context, Stats s, Stats prev) {
    final t = Theme.of(context);
    BarChartGroupData g(int x, int a, int b) => BarChartGroupData(x: x, barsSpace: 6, barRods: [
          BarChartRodData(toY: b / 100, color: t.colorScheme.onSurfaceVariant.withValues(alpha: .5), width: 18, borderRadius: BorderRadius.circular(6)),
          BarChartRodData(toY: a / 100, color: t.colorScheme.primary, width: 18, borderRadius: BorderRadius.circular(6)),
        ]);
    return Semantics(
      label: 'Comparaison : gris = période précédente, couleur = période affichée',
      child: BarChart(BarChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(enabled: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, m) => Text(v == 0 ? 'Revenus' : 'Dépenses', style: t.textTheme.labelSmall),
            ),
          ),
        ),
        barGroups: [g(0, s.income, prev.income), g(1, s.expense, prev.expense)],
      )),
    );
  }

  Widget _detail(BuildContext context, Stats s, String main) {
    final list = [...(_group == _Group.account ? s.byAccount : (_income ? s.byCategoryIncome : s.byCategoryExpense))];
    if (_sort == _Sort.name) list.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    final total = list.fold<int>(0, (a, b) => a + b.cents);
    if (list.isEmpty) return const EmptyState(icon: Icons.bar_chart_rounded, text: 'Rien sur cette période');
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Column(children: [
        for (final e in list)
          ListTile(
            leading: CategoryAvatar(iconKey: e.icon, color: e.color, size: 34),
            title: Text(e.label),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : e.cents / total,
                color: categoryColor(context, e.color),
                semanticsLabel: e.label,
                semanticsValue: '${total == 0 ? 0 : (e.cents * 100 / total).round()} %',
              ),
            ),
            trailing: MoneyText(Money(e.cents, main)),
            onTap: _group == _Group.category ? () => context.push('/transactions?category=${e.id ?? 0}') : null,
          ),
      ]),
    );
  }
}
