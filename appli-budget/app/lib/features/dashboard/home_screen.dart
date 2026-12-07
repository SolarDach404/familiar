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

class HomeData {
  HomeData(this.total, this.missing, this.income, this.expense, this.byCat, this.recent, this.accounts, this.currency);
  final int total;
  final Set<String> missing;
  final int income;
  final int expense;
  final List<CategoryTotal> byCat;
  final List<TxView> recent;
  final List<AccountBalance> accounts;
  final String currency;
}

final homeProvider = FutureProvider.family<HomeData, (Period, TxType)>((ref, key) async {
  ref.watch(dbTickProvider);
  final repo = ref.watch(repoProvider);
  final (period, type) = key;
  final accs = await repo.balances();
  final (total, missing) = await repo.grandTotal(accs);
  final (inc, exp) = await repo.incomeExpense(period);
  return HomeData(
    total,
    missing,
    inc,
    exp,
    await repo.totalsByCategory(period, type),
    await repo.transactions(period: period, limit: 6),
    accs,
    await repo.mainCurrency(),
  );
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _origin = 10000;
  final pager = PageController(initialPage: _origin);
  int offset = 0;
  PeriodKind kind = PeriodKind.month;
  TxType ring = TxType.expense;

  Period _period(int msd) => Period.containing(kind, DateTime.now(), monthStartDay: msd).shift(offset);

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final msd = ref.watch(monthStartDayProvider).value ?? 1;
    final period = _period(msd);
    final h = DateTime.now().hour;
    final hello = h < 5 ? 'Bonsoir' : h < 12 ? 'Bonjour' : h < 18 ? 'Bon après-midi' : 'Bonsoir';
    return AuroraBackground(
      child: Scaffold(
        floatingActionButton: FloatingActionButton(
          tooltip: 'Ajouter une opération',
          onPressed: () => context.push('/add'),
          child: const Icon(Icons.add_rounded, size: 30),
        ),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(formatDay(DateTime.now()).toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
                    GlowText('$hello ✦', style: Theme.of(context).textTheme.headlineMedium),
                  ]),
                ),
                IconButton(tooltip: 'Rechercher', onPressed: () => context.push('/search'), icon: const Icon(Icons.search_rounded)),
                PopupMenuButton<PeriodKind>(
                  tooltip: 'Type de période',
                  icon: const Icon(Icons.date_range_rounded),
                  initialValue: kind,
                  onSelected: (k) => setState(() {
                    kind = k;
                    offset = 0;
                    pager.jumpToPage(_origin);
                  }),
                  itemBuilder: (_) => [
                    for (final k in [PeriodKind.day, PeriodKind.week, PeriodKind.month, PeriodKind.year])
                      PopupMenuItem(value: k, child: Text(k.label)),
                  ],
                ),
              ]),
            ),
            PeriodBar(
              period: period,
              onShift: (d) => pager.animateToPage(_origin + offset + d,
                  duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic),
              onTapLabel: () => pager.animateToPage(_origin,
                  duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic),
            ),
            Expanded(
              child: PageView.builder(
                controller: pager,
                onPageChanged: (p) => setState(() => offset = p - _origin),
                itemBuilder: (_, page) {
                  final p = Period.containing(kind, DateTime.now(), monthStartDay: msd).shift(page - _origin);
                  return _HomePage(period: p, ring: ring, onRing: (t) => setState(() => ring = t), s: s);
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HomePage extends ConsumerWidget {
  const _HomePage({required this.period, required this.ring, required this.onRing, required this.s});
  final Period period;
  final TxType ring;
  final void Function(TxType) onRing;
  final BriefingStyle s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(homeProvider((period, ring)));
    return data.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Erreur : $e')),
      data: (d) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        children: [
          _BalanceCard(d: d, period: period),
          const SizedBox(height: 14),
          _RingCard(d: d, ring: ring, onRing: onRing, period: period),
          if (d.accounts.isNotEmpty) ...[
            SectionLabel('Comptes', trailing: TextButton(onPressed: () => context.push('/accounts'), child: const Text('Tout voir'))),
            SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: d.accounts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final b = d.accounts[i];
                  return SizedBox(
                    width: 170,
                    child: GlassCard(
                      padding: const EdgeInsets.all(12),
                      onTap: () => context.push('/ops?account=${b.account.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(iconFor(b.account.icon), size: 18, color: s.readable(Color(b.account.color))),
                          const SizedBox(width: 6),
                          Expanded(child: Text(b.account.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: s.mute))),
                        ]),
                        const Spacer(),
                        AmountText(b.balance, b.account.currency,
                            style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ],
          SectionLabel('Dernières opérations',
              trailing: TextButton(onPressed: () => context.push('/ops'), child: const Text('Tout voir'))),
          if (d.recent.isEmpty)
            const GlassCard(child: EmptyState('Rien sur cette période. Appuie sur + pour noter une dépense.'))
          else
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final v in d.recent) TxTile(v, showDate: true, onTap: () => context.push('/edit/${v.tx.id}')),
              ]),
            ),
        ],
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.d, required this.period});
  final HomeData d;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final t = Theme.of(context).textTheme;
    final net = d.income - d.expense;
    return GlassCard(
      hero: true,
      radius: 30,
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('SOLDE TOTAL', style: t.labelSmall),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: GlowText(formatMoney(d.total, d.currency),
              style: t.displaySmall!.copyWith(fontWeight: FontWeight.w800, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        if (d.missing.isNotEmpty)
          Text('Sans taux pour ${d.missing.join(', ')} : non compté', style: TextStyle(color: s.danger, fontSize: 12)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _Stat(label: 'Revenus', cents: d.income, currency: d.currency, color: s.ok, icon: Icons.north_east_rounded)),
          Expanded(child: _Stat(label: 'Dépenses', cents: d.expense, currency: d.currency, color: s.danger, icon: Icons.south_east_rounded)),
          Expanded(child: _Stat(label: 'Bilan', cents: net, currency: d.currency, color: net >= 0 ? s.ok : s.danger, icon: Icons.balance_rounded)),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.cents, required this.currency, required this.color, required this.icon});
  final String label;
  final int cents;
  final String currency;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: s.mute, fontSize: 12)),
      ]),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: AmountText(cents, currency, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      ),
    ]);
  }
}

class _RingCard extends StatelessWidget {
  const _RingCard({required this.d, required this.ring, required this.onRing, required this.period});
  final HomeData d;
  final TxType ring;
  final void Function(TxType) onRing;
  final Period period;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final total = d.byCat.fold<int>(0, (a, b) => a + b.total);
    Color colorOf(CategoryTotal c) => s.readable(c.category == null ? s.mute : Color(c.category!.color));
    return GlassCard(
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(ring == TxType.expense ? 'Dépenses par catégorie' : 'Revenus par catégorie',
              style: Theme.of(context).textTheme.titleMedium)),
          SegmentedButton<TxType>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: const [
              ButtonSegment(value: TxType.expense, label: Text('Dép.')),
              ButtonSegment(value: TxType.income, label: Text('Rev.')),
            ],
            selected: {ring},
            onSelectionChanged: (v) => onRing(v.first),
          ),
        ]),
        const SizedBox(height: 12),
        if (total == 0)
          const EmptyState('Aucune opération sur cette période.', icon: Icons.donut_large_rounded)
        else ...[
          SizedBox(
            height: 190,
            child: Stack(alignment: Alignment.center, children: [
              Semantics(
                label: 'Anneau des ${ring == TxType.expense ? 'dépenses' : 'revenus'} par catégorie',
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 62,
                    startDegreeOffset: -90,
                    sections: [
                      for (final c in d.byCat)
                        PieChartSectionData(value: c.total.toDouble(), color: colorOf(c), radius: 22, showTitle: false),
                    ],
                  ),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('TOTAL', style: Theme.of(context).textTheme.labelSmall),
                AmountText(total, d.currency, style: Theme.of(context).textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w800)),
              ]),
            ]),
          ),
          const SizedBox(height: 8),
          for (final c in d.byCat.take(8))
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push(
                  '/ops?from=${isoDate(period.start)}&to=${isoDate(period.lastDay)}&cat=${c.category?.id ?? 'none'}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(children: [
                  Icon(c.category == null ? Icons.help_outline_rounded : iconFor(c.category!.icon), size: 18, color: colorOf(c)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(c.category?.name ?? 'Sans catégorie', maxLines: 1, overflow: TextOverflow.ellipsis)),
                  Text('${(c.total * 100 / total).round()} %', style: TextStyle(color: s.mute, fontSize: 12)),
                  const SizedBox(width: 10),
                  AmountText(c.total, d.currency, style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}
