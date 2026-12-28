import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../data/repo.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import '../backup/csv_export.dart';

/// Filtres de recherche (texte, montant, catégorie, compte, période, statut).
@immutable
class TxFilter {
  const TxFilter({
    this.text = '',
    this.period,
    this.type,
    this.accountIds = const {},
    this.categoryIds = const {},
    this.uncategorized = false,
    this.status,
    this.minAmount,
    this.maxAmount,
    this.sortByAmount = false,
  });
  final String text;
  final Period? period;
  final TxType? type;
  final Set<int> accountIds;
  final Set<int> categoryIds;
  final bool uncategorized;
  final TxStatus? status;
  final int? minAmount;
  final int? maxAmount;
  final bool sortByAmount;

  TxFilter copyWith({
    String? text,
    Period? period,
    bool clearPeriod = false,
    TxType? type,
    bool clearType = false,
    Set<int>? accountIds,
    Set<int>? categoryIds,
    bool? uncategorized,
    TxStatus? status,
    bool clearStatus = false,
    int? minAmount,
    int? maxAmount,
    bool clearAmounts = false,
    bool? sortByAmount,
  }) =>
      TxFilter(
        text: text ?? this.text,
        period: clearPeriod ? null : (period ?? this.period),
        type: clearType ? null : (type ?? this.type),
        accountIds: accountIds ?? this.accountIds,
        categoryIds: categoryIds ?? this.categoryIds,
        uncategorized: uncategorized ?? this.uncategorized,
        status: clearStatus ? null : (status ?? this.status),
        minAmount: clearAmounts ? null : (minAmount ?? this.minAmount),
        maxAmount: clearAmounts ? null : (maxAmount ?? this.maxAmount),
        sortByAmount: sortByAmount ?? this.sortByAmount,
      );

  /// Un virement n'est ni une dépense, ni un revenu, et n'a pas de catégorie.
  bool get showsTransfers =>
      type == null && categoryIds.isEmpty && !uncategorized && status != TxStatus.planned;

  bool get active =>
      period != null ||
      type != null ||
      accountIds.isNotEmpty ||
      categoryIds.isNotEmpty ||
      uncategorized ||
      status != null ||
      minAmount != null ||
      maxAmount != null;

  @override
  bool operator ==(Object other) =>
      other is TxFilter &&
      other.text == text &&
      other.period == period &&
      other.type == type &&
      _setEq(other.accountIds, accountIds) &&
      _setEq(other.categoryIds, categoryIds) &&
      other.uncategorized == uncategorized &&
      other.status == status &&
      other.minAmount == minAmount &&
      other.maxAmount == maxAmount &&
      other.sortByAmount == sortByAmount;
  @override
  int get hashCode => Object.hash(text, period, type, Object.hashAllUnordered(accountIds),
      Object.hashAllUnordered(categoryIds), uncategorized, status, minAmount, maxAmount, sortByAmount);
}

bool _setEq(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);

final filteredTxProvider = FutureProvider.family<List<TxView>, TxFilter>((ref, f) async {
  ref.watch(dbTickProvider);
  final repo = ref.watch(repoProvider);
  // Une catégorie de premier niveau inclut ses sous-catégories.
  Set<int>? cats;
  if (f.categoryIds.isNotEmpty) {
    final all = await repo.categories(includeArchived: true);
    cats = {
      ...f.categoryIds,
      for (final c in all)
        if (c.parentId != null && f.categoryIds.contains(c.parentId)) c.id,
    };
  }
  return repo.transactions(
    period: f.period,
    type: f.type,
    accountIds: f.accountIds,
    categoryIds: cats,
    uncategorizedOnly: f.uncategorized,
    status: f.status,
    text: f.text,
    minAmount: f.minAmount,
    maxAmount: f.maxAmount,
    sortByAmount: f.sortByAmount,
  );
});

final filteredTransfersProvider = FutureProvider.family<List<TransferView>, TxFilter>((ref, f) async {
  ref.watch(dbTickProvider);
  if (!f.showsTransfers) return const [];
  return ref.watch(repoProvider).transfers(
        period: f.period,
        accountIds: f.accountIds,
        text: f.text,
        minAmount: f.minAmount,
        maxAmount: f.maxAmount,
      );
});

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key, this.initial = const TxFilter(), this.searchMode = false});
  final TxFilter initial;
  final bool searchMode;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late TxFilter f = widget.initial;
  final search = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final list = ref.watch(filteredTxProvider(f));
    final transfers = ref.watch(filteredTransfersProvider(f)).value ?? const <TransferView>[];
    final cur = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    return AppPage(
      title: widget.searchMode ? 'Recherche' : 'Opérations',
      actions: [
        IconButton(
          tooltip: f.sortByAmount ? 'Trier par date' : 'Trier par montant',
          icon: Icon(f.sortByAmount ? Icons.event_rounded : Icons.sort_rounded),
          onPressed: () => setState(() => f = f.copyWith(sortByAmount: !f.sortByAmount)),
        ),
        IconButton(
          tooltip: 'Exporter en CSV',
          icon: const Icon(Icons.ios_share_rounded),
          onPressed: () async {
            final items = list.value;
            if (items == null || items.isEmpty) return;
            final r = await exportTransactionsCsv(items);
            if (context.mounted) toast(context, r);
          },
        ),
        IconButton(
          tooltip: 'Virement',
          icon: const Icon(Icons.swap_horiz_rounded),
          onPressed: () => context.push('/transfer'),
        ),
      ],
      fab: FloatingActionButton(
        tooltip: 'Ajouter',
        onPressed: () => context.push('/add'),
        child: const Icon(Icons.add_rounded),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          TextField(
            controller: search,
            autofocus: widget.searchMode,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Note, catégorie, compte…',
              suffixIcon: IconButton(
                tooltip: 'Filtres',
                icon: Badge(isLabelVisible: f.active, child: const Icon(Icons.tune_rounded)),
                onPressed: _filters,
              ),
            ),
            onChanged: (v) => setState(() => f = f.copyWith(text: v)),
          ),
          if (f.active)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                if (f.period != null)
                  InputChip(label: Text(f.period!.label), onDeleted: () => setState(() => f = f.copyWith(clearPeriod: true))),
                if (f.type != null)
                  InputChip(
                      label: Text(f.type == TxType.expense ? 'Dépenses' : 'Revenus'),
                      onDeleted: () => setState(() => f = f.copyWith(clearType: true))),
                if (f.status != null)
                  InputChip(
                      label: Text(f.status == TxStatus.planned ? 'Prévues' : 'Payées'),
                      onDeleted: () => setState(() => f = f.copyWith(clearStatus: true))),
                if (f.categoryIds.isNotEmpty || f.uncategorized)
                  InputChip(
                      label: Text(f.uncategorized ? 'Sans catégorie' : '${f.categoryIds.length} catégorie(s)'),
                      onDeleted: () => setState(() => f = f.copyWith(categoryIds: {}, uncategorized: false))),
                if (f.accountIds.isNotEmpty)
                  InputChip(
                      label: Text('${f.accountIds.length} compte(s)'),
                      onDeleted: () => setState(() => f = f.copyWith(accountIds: {}))),
                if (f.minAmount != null || f.maxAmount != null)
                  InputChip(
                      label: Text('${f.minAmount == null ? '' : formatMoney(f.minAmount!, cur)} – ${f.maxAmount == null ? '' : formatMoney(f.maxAmount!, cur)}'),
                      onDeleted: () => setState(() => f = f.copyWith(clearAmounts: true))),
              ]),
            ),
          list.when(
            loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('$e'),
            data: (items) {
              if (items.isEmpty && transfers.isEmpty) return const EmptyState('Aucune opération trouvée.', icon: Icons.search_off_rounded);
              var inc = 0, exp = 0;
              for (final v in items) {
                if (v.tx.status != TxStatus.paid || v.account.currency != cur) continue;
                if (v.tx.type == TxType.income) {
                  inc += v.tx.amount;
                } else {
                  exp += v.tx.amount;
                }
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 12),
                GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(children: [
                    Expanded(child: Text('${items.length} opération(s)${transfers.isEmpty ? '' : ' · ${transfers.length} virement(s)'}', style: TextStyle(color: s.mute))),
                    AmountText(inc, cur, colored: true, showSign: true),
                    const SizedBox(width: 12),
                    AmountText(-exp, cur, colored: true, showSign: true),
                  ]),
                ),
                if (f.sortByAmount)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Column(
                          children: movementTiles(context, items, transfers, accountIds: f.accountIds, byAmount: true)),
                    ),
                  )
                else
                  TxDayList(items, transfers: transfers, accountIds: f.accountIds),
              ]);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _filters() async {
    final r = await showModalBottomSheet<TxFilter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(f),
    );
    if (r != null) setState(() => f = r);
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet(this.initial);
  final TxFilter initial;
  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late TxFilter f = widget.initial;
  late final minC = TextEditingController(text: f.minAmount == null ? '' : centsToInput(f.minAmount!));
  late final maxC = TextEditingController(text: f.maxAmount == null ? '' : centsToInput(f.maxAmount!));

  @override
  Widget build(BuildContext context) {
    final cats = (ref.watch(categoriesProvider).value ?? []).where((c) => c.parentId == null && !c.archived);
    final accs = ref.watch(allAccountsProvider).value ?? [];
    final msd = ref.watch(monthStartDayProvider).value ?? 1;
    final now = DateTime.now();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text('Filtres', style: Theme.of(context).textTheme.titleLarge),
          const SectionLabel('Période'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(label: const Text('Tout'), selected: f.period == null, onSelected: (_) => setState(() => f = f.copyWith(clearPeriod: true))),
            for (final k in [PeriodKind.week, PeriodKind.month, PeriodKind.year])
              ChoiceChip(
                label: Text('${k == PeriodKind.month ? 'Ce' : 'Cette'} ${k.label.toLowerCase()}'),
                selected: f.period == Period.containing(k, now, monthStartDay: msd),
                onSelected: (_) => setState(() => f = f.copyWith(period: Period.containing(k, now, monthStartDay: msd))),
              ),
            ActionChip(
              avatar: const Icon(Icons.date_range_rounded, size: 18),
              label: Text(f.period?.kind == PeriodKind.custom ? f.period!.label : 'Dates…'),
              onPressed: () async {
                final r = await showDateRangePicker(
                    context: context, firstDate: DateTime(2000), lastDate: DateTime(2100), locale: const Locale('fr'));
                if (r != null) setState(() => f = f.copyWith(period: Period.range(r.start, r.end)));
              },
            ),
          ]),
          const SectionLabel('Type et statut'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            FilterChip(label: const Text('Dépenses'), selected: f.type == TxType.expense,
                onSelected: (v) => setState(() => f = v ? f.copyWith(type: TxType.expense) : f.copyWith(clearType: true))),
            FilterChip(label: const Text('Revenus'), selected: f.type == TxType.income,
                onSelected: (v) => setState(() => f = v ? f.copyWith(type: TxType.income) : f.copyWith(clearType: true))),
            FilterChip(label: const Text('Payées'), selected: f.status == TxStatus.paid,
                onSelected: (v) => setState(() => f = v ? f.copyWith(status: TxStatus.paid) : f.copyWith(clearStatus: true))),
            FilterChip(label: const Text('Prévues'), selected: f.status == TxStatus.planned,
                onSelected: (v) => setState(() => f = v ? f.copyWith(status: TxStatus.planned) : f.copyWith(clearStatus: true))),
          ]),
          const SectionLabel('Montant'),
          Row(children: [
            Expanded(child: AmountField(controller: minC, label: 'Minimum')),
            const SizedBox(width: 12),
            Expanded(child: AmountField(controller: maxC, label: 'Maximum')),
          ]),
          const SectionLabel('Comptes'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in accs)
              FilterChip(
                label: Text(b.account.name),
                selected: f.accountIds.contains(b.account.id),
                onSelected: (v) => setState(() => f = f.copyWith(
                    accountIds: v ? {...f.accountIds, b.account.id} : ({...f.accountIds}..remove(b.account.id)))),
              ),
          ]),
          const SectionLabel('Catégories'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            FilterChip(
              label: const Text('Sans catégorie'),
              selected: f.uncategorized,
              onSelected: (v) => setState(() => f = f.copyWith(uncategorized: v, categoryIds: v ? {} : f.categoryIds)),
            ),
            for (final c in cats)
              FilterChip(
                label: Text(c.name),
                selected: f.categoryIds.contains(c.id),
                onSelected: (v) => setState(() => f = f.copyWith(
                    uncategorized: false,
                    categoryIds: v ? {...f.categoryIds, c.id} : ({...f.categoryIds}..remove(c.id)))),
              ),
          ]),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, TxFilter(text: f.text)),
                child: const Text('Tout effacer'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  final mn = parseCents(minC.text), mx = parseCents(maxC.text);
                  Navigator.pop(
                      context,
                      TxFilter(
                        text: f.text,
                        period: f.period,
                        type: f.type,
                        accountIds: f.accountIds,
                        categoryIds: f.categoryIds,
                        uncategorized: f.uncategorized,
                        status: f.status,
                        minAmount: mn,
                        maxAmount: mx,
                        sortByAmount: f.sortByAmount,
                      ));
                },
                child: const Text('Appliquer'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
