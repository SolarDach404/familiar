import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../data/repo.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import '../recurring/engine.dart';

class ReportData {
  ReportData({
    required this.currency,
    required this.income,
    required this.expense,
    required this.prevIncome,
    required this.prevExpense,
    required this.byCat,
    required this.prevByCat,
    required this.byAccount,
    required this.curve,
  });
  final String currency;
  final int income, expense, prevIncome, prevExpense;
  final List<CategoryTotal> byCat;
  final Map<int?, int> prevByCat;
  final List<(Account, int, int)> byAccount; // compte, entrées, sorties
  final List<(DateTime, int)> curve;
}

final reportProvider = FutureProvider.family<ReportData, (Period, TxType)>((ref, key) async {
  ref.watch(dbTickProvider);
  final repo = ref.watch(repoProvider);
  final (p, type) = key;
  final (inc, exp) = await repo.incomeExpense(p);
  final (pinc, pexp) = await repo.incomeExpense(p.previous);
  final prev = await repo.totalsByCategory(p.previous, type);
  final list = await repo.transactions(period: p, status: TxStatus.paid);
  final perAcc = <int, (Account, int, int)>{};
  for (final v in list) {
    final cur = perAcc[v.account.id] ?? (v.account, 0, 0);
    perAcc[v.account.id] = v.tx.type == TxType.income
        ? (cur.$1, cur.$2 + v.tx.amount, cur.$3)
        : (cur.$1, cur.$2, cur.$3 + v.tx.amount);
  }
  return ReportData(
    currency: await repo.mainCurrency(),
    income: inc,
    expense: exp,
    prevIncome: pinc,
    prevExpense: pexp,
    byCat: await repo.totalsByCategory(p, type),
    prevByCat: {for (final c in prev) c.category?.id: c.total},
    byAccount: perAcc.values.toList(),
    curve: p.days <= 400 ? await repo.balanceCurve(p) : const [],
  );
});

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  PeriodKind kind = PeriodKind.month;
  int offset = 0;
  Period? custom;
  TxType type = TxType.expense;

  @override
  Widget build(BuildContext context) {
    final msd = ref.watch(monthStartDayProvider).value ?? 1;
    final period = custom ?? Period.containing(kind, DateTime.now(), monthStartDay: msd).shift(offset);
    final data = ref.watch(reportProvider((period, type)));
    return AppPage(
      title: 'Rapports',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final k in PeriodKind.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(k.label),
                    selected: custom == null ? kind == k : k == PeriodKind.custom,
                    onSelected: (_) async {
                      if (k == PeriodKind.custom) {
                        final r = await showDateRangePicker(
                            context: context, firstDate: DateTime(2000), lastDate: DateTime(2100), locale: const Locale('fr'));
                        if (r != null) setState(() => custom = Period.range(r.start, r.end));
                      } else {
                        setState(() {
                          custom = null;
                          kind = k;
                          offset = 0;
                        });
                      }
                    },
                  ),
                ),
            ]),
          ),
          GestureDetector(
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 200) return;
              setState(() {
                if (custom != null) {
                  custom = custom!.shift(v < 0 ? 1 : -1);
                } else {
                  offset += v < 0 ? 1 : -1;
                }
              });
            },
            child: PeriodBar(
              period: period,
              onShift: (d) => setState(() {
                if (custom != null) {
                  custom = custom!.shift(d);
                } else {
                  offset += d;
                }
              }),
            ),
          ),
          data.when(
            loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('$e'),
            data: (d) => _Body(d: d, period: period, type: type, onType: (t) => setState(() => type = t)),
          ),
          const SizedBox(height: 14),
          const _ForecastCard(),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.d, required this.period, required this.type, required this.onType});
  final ReportData d;
  final Period period;
  final TxType type;
  final void Function(TxType) onType;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final t = Theme.of(context).textTheme;
    String delta(int now, int before) {
      if (before == 0) return now == 0 ? '=' : 'nouveau';
      final p = ((now - before) * 100 / before).round();
      return '${p >= 0 ? '+' : '−'}${p.abs()} %';
    }

    final total = d.byCat.fold<int>(0, (a, b) => a + b.total);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassCard(
        hero: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('COMPARAISON AVEC LA PÉRIODE PRÉCÉDENTE', style: t.labelSmall),
          const SizedBox(height: 10),
          _CompareRow(label: 'Revenus', now: d.income, before: d.prevIncome, currency: d.currency, color: s.ok, delta: delta(d.income, d.prevIncome)),
          const SizedBox(height: 8),
          _CompareRow(label: 'Dépenses', now: d.expense, before: d.prevExpense, currency: d.currency, color: s.danger, delta: delta(d.expense, d.prevExpense)),
          const Divider(height: 24),
          Row(children: [
            const Expanded(child: Text('Bilan')),
            AmountText(d.income - d.expense, d.currency, colored: true, showSign: true, style: t.titleMedium!.copyWith(fontWeight: FontWeight.w800)),
          ]),
        ]),
      ),
      if (d.curve.length > 1) ...[
        const SectionLabel('Courbe du solde'),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
          child: SizedBox(height: 180, child: _Curve(d.curve, d.currency)),
        ),
      ],
      SectionLabel('Par catégorie',
          trailing: SegmentedButton<TxType>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [ButtonSegment(value: TxType.expense, label: Text('Dép.')), ButtonSegment(value: TxType.income, label: Text('Rev.'))],
            selected: {type},
            onSelectionChanged: (v) => onType(v.first),
          )),
      GlassCard(
        child: d.byCat.isEmpty
            ? const EmptyState('Rien sur cette période.')
            : Column(children: [
                for (final c in d.byCat)
                  InkWell(
                    onTap: () => context.push('/list?from=${isoDate(period.start)}&to=${isoDate(period.lastDay)}&cat=${c.category?.id ?? 'none'}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Icon(c.category == null ? Icons.help_outline_rounded : iconFor(c.category!.icon), size: 18,
                              color: s.readable(Color(c.category?.color ?? s.mute.toARGB32()))),
                          const SizedBox(width: 8),
                          Expanded(child: Text(c.category?.name ?? 'Sans catégorie')),
                          Text(delta(c.total, d.prevByCat[c.category?.id] ?? 0), style: TextStyle(color: s.mute, fontSize: 12)),
                          const SizedBox(width: 10),
                          AmountText(c.total, d.currency, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ]),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : c.total / total,
                            minHeight: 6,
                            color: s.readable(Color(c.category?.color ?? s.mute.toARGB32())),
                          ),
                        ),
                      ]),
                    ),
                  ),
              ]),
      ),
      if (d.byAccount.isNotEmpty) ...[
        const SectionLabel('Par compte'),
        GlassCard(
          child: Column(children: [
            for (final (a, inc, out) in d.byAccount)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconBadge(icon: iconFor(a.icon), color: Color(a.color), size: 34),
                title: Text(a.name),
                subtitle: Text('${formatMoney(inc, a.currency, showSign: true)}  ·  ${formatMoney(-out, a.currency)}'),
                trailing: AmountText(inc - out, a.currency, colored: true, showSign: true),
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.label, required this.now, required this.before, required this.currency, required this.color, required this.delta});
  final String label;
  final int now, before;
  final String currency;
  final Color color;
  final String delta;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Expanded(child: Text(label)),
      Text('avant ${formatMoney(before, currency)}', style: TextStyle(color: s.mute, fontSize: 12)),
      const SizedBox(width: 8),
      Text(delta, style: TextStyle(color: s.mute, fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(width: 8),
      AmountText(now, currency, style: const TextStyle(fontWeight: FontWeight.w700)),
    ]);
  }
}

class _Curve extends StatelessWidget {
  const _Curve(this.points, this.currency);
  final List<(DateTime, int)> points;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final spots = [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].$2 / 100)];
    return Semantics(
      label: 'Courbe du solde : de ${formatMoney(points.first.$2, currency)} à ${formatMoney(points.last.$2, currency)}',
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: s.sheen.withValues(alpha: 0.06), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 52,
                getTitlesWidget: (v, meta) => Text(formatMoney((v * 100).round(), currency, showCurrency: false).split(',').first,
                    style: TextStyle(color: s.mute, fontSize: 10)),
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => s.bg,
              getTooltipItems: (items) => [
                for (final it in items)
                  LineTooltipItem(
                    '${formatShortDate(points[it.x.toInt()].$1)}\n${formatMoney(points[it.x.toInt()].$2, currency)}',
                    TextStyle(color: s.ink, fontSize: 12),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.2,
              preventCurveOverShooting: true,
              color: s.accent,
              barWidth: 3,
              dotData: const FlDotData(show: false),
              shadow: Shadow(color: s.accent.withValues(alpha: 0.5 * s.glow), blurRadius: 12),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [s.accent.withValues(alpha: 0.25), s.accent.withValues(alpha: 0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Prévision du solde à une date future.
class _ForecastCard extends ConsumerStatefulWidget {
  const _ForecastCard();
  @override
  ConsumerState<_ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends ConsumerState<_ForecastCard> {
  DateTime date = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  int? value;

  @override
  void initState() {
    super.initState();
    _compute();
  }

  Future<void> _compute() async {
    final v = await forecastBalance(ref.read(repoProvider), date);
    if (mounted) setState(() => value = v);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dbTickProvider, (_, _) => _compute());
    final cur = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final s = context.bs;
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('PRÉVISION', style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Text('Solde total prévu le ${formatShortDate(date)}',
                style: Theme.of(context).textTheme.bodyMedium),
          ),
          IconButton(
            tooltip: 'Changer la date',
            icon: const Icon(Icons.edit_calendar_rounded),
            onPressed: () async {
              final today = dateOnly(DateTime.now());
              final d = await showDatePicker(
                  context: context, initialDate: date.isBefore(today) ? today : date, firstDate: today, lastDate: DateTime(2100), locale: const Locale('fr'));
              if (d != null) {
                setState(() => date = d);
                _compute();
              }
            },
          ),
        ]),
        GlowText(value == null ? '…' : formatMoney(value!, cur), style: Theme.of(context).textTheme.headlineSmall!.copyWith(fontWeight: FontWeight.w800)),
        Text('Solde actuel + opérations prévues + récurrences à venir.', style: TextStyle(color: s.mute, fontSize: 12)),
      ]),
    );
  }
}
