import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/period_bar.dart';
import '../common/widgets.dart';

/// Liste d'opérations groupées par jour. Réutilisée par l'onglet « Opérations » et la recherche.
class TxList extends ConsumerWidget {
  const TxList({super.key, required this.rows, this.transfers = const [], this.header});
  final List<TxView> rows;
  final List<Transfer> transfers;
  final Widget? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = {for (final a in ref.watch(allAccountsProvider).value ?? const <Account>[]) a.id: a};
    final byDay = <String, List<Object>>{};
    for (final r in rows) {
      byDay.putIfAbsent(r.tx.day, () => []).add(r);
    }
    for (final t in transfers) {
      byDay.putIfAbsent(t.day, () => []).add(t);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    final t = Theme.of(context);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
      itemCount: days.length + 1 + (days.isEmpty ? 1 : 0),
      itemBuilder: (c, i) {
        if (i == 0) return header ?? const SizedBox.shrink();
        if (days.isEmpty) return const EmptyState(icon: Icons.receipt_long_rounded, text: 'Aucune opération');
        final day = days[i - 1];
        final items = byDay[day]!;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(longDate(parseDay(day))),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Column(children: [
              for (final it in items)
                if (it is TxView)
                  ListTile(
                    leading: CategoryAvatar(category: it.category, size: 38),
                    title: Text(it.category?.name ?? 'Sans catégorie'),
                    subtitle: Text(
                      [
                        it.account.name,
                        if (it.tx.status == TxStatus.planned) 'prévue',
                        if (it.tx.originalCurrency != null)
                          format(Money(it.tx.originalAmount ?? 0, it.tx.originalCurrency!)),
                        if (it.tx.note.isNotEmpty) it.tx.note.replaceAll('\n', ' '),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Opacity(
                      opacity: it.tx.status == TxStatus.planned ? .6 : 1,
                      child: MoneyText(
                        Money(it.tx.type == TxType.expense ? -it.tx.amount : it.tx.amount, it.account.currency),
                        colored: true,
                        signed: true,
                      ),
                    ),
                    onTap: () => context.push('/add', extra: it.tx),
                  )
                else if (it is Transfer)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: t.colorScheme.onSurface.withValues(alpha: .1),
                      child: Icon(Icons.swap_horiz_rounded, color: t.colorScheme.onSurface, semanticLabel: 'Virement'),
                    ),
                    title: const Text('Virement'),
                    subtitle: Text('${accounts[it.fromAccountId]?.name ?? '?'} → ${accounts[it.toAccountId]?.name ?? '?'}'
                        '${it.note.isEmpty ? '' : ' · ${it.note}'}'),
                    trailing: MoneyText(Money(it.fromAmount, it.fromCurrency)),
                    onLongPress: () async {
                      if (await confirm(c, 'Supprimer le virement ?', 'Les deux comptes seront corrigés.', ok: 'Supprimer')) {
                        await ref.read(repositoryProvider).deleteTransfer(it.id);
                      }
                    },
                  ),
            ]),
          ),
        ]);
      },
    );
  }
}

final _periodTransfersProvider = StreamProvider<List<Transfer>>((ref) {
  final p = ref.watch(periodProvider);
  return ref.watch(repositoryProvider).watchTransfers(fromDay: p.startKey, toDay: p.endKey);
});

/// Onglet « Opérations » : opérations et virements de la période.
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key, this.categoryId});
  final int? categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(periodProvider);
    final rows = categoryId == null
        ? ref.watch(periodTransactionsProvider)
        : ref.watch(_filteredProvider((p.startKey, p.endKey, categoryId!)));
    final transfers = categoryId == null ? (ref.watch(_periodTransfersProvider).value ?? const []) : const <Transfer>[];
    return rows.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Erreur : $e')),
      data: (r) => TxList(rows: r, transfers: transfers, header: const PeriodBar()),
    );
  }
}

final _filteredProvider = StreamProvider.family<List<TxView>, (String, String, int)>((ref, k) {
  return ref.watch(repositoryProvider).watchTransactions(k.$3 == 0
      ? TxFilter(fromDay: k.$1, toDay: k.$2)
      : TxFilter(fromDay: k.$1, toDay: k.$2, categoryIds: {k.$3}));
});

/// Écran autonome (depuis l'accueil, filtré par catégorie).
class CategoryTransactionsPage extends ConsumerWidget {
  const CategoryTransactionsPage({super.key, required this.categoryId});
  final int categoryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider).value ?? const <Category>[];
    final name = categoryId == 0 ? 'Sans catégorie' : (cats.where((c) => c.id == categoryId).firstOrNull?.name ?? '');
    final p = ref.watch(periodProvider);
    final rows = categoryId == 0
        ? ref.watch(_uncategorizedProvider((p.startKey, p.endKey)))
        : ref.watch(_filteredProvider((p.startKey, p.endKey, categoryId)));
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: rows.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (r) => TxList(rows: r, header: const PeriodBar()),
      ),
    );
  }
}

final _uncategorizedProvider = StreamProvider.family<List<TxView>, (String, String)>((ref, k) => ref
    .watch(repositoryProvider)
    .watchTransactions(TxFilter(fromDay: k.$1, toDay: k.$2))
    .map((l) => l.where((v) => v.category == null).toList()));

/// Recherche et filtres : texte, montant, catégorie, compte, période, statut.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _text = '';
  final _min = TextEditingController(), _max = TextEditingController();
  final Set<int> _cats = {}, _accs = {};
  TxStatus? _status;
  TxType? _type;
  DateTimeRange? _range;
  bool _showFilters = false;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  int? _cents(TextEditingController c) {
    try {
      return c.text.trim().isEmpty ? null : parseCents(c.text);
    } on FormatException {
      return null;
    }
  }

  TxFilter get _filter => TxFilter(
        text: _text,
        minCents: _cents(_min),
        maxCents: _cents(_max),
        categoryIds: _cats.isEmpty ? null : _cats,
        accountIds: _accs.isEmpty ? null : _accs,
        status: _status,
        type: _type,
        fromDay: _range == null ? null : dayKey(_range!.start),
        toDay: _range == null ? null : dayKey(_range!.end),
      );

  @override
  Widget build(BuildContext context) {
    final cats = (ref.watch(categoriesProvider).value ?? const <Category>[]).where((c) => c.parentId == null).toList();
    final accs = ref.watch(allAccountsProvider).value ?? const <Account>[];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Rechercher (note, catégorie, compte)', border: InputBorder.none),
          onChanged: (v) => setState(() => _text = v),
        ),
        actions: [
          IconButton(
            tooltip: 'Filtres',
            icon: Icon(_showFilters ? Icons.filter_alt_rounded : Icons.filter_alt_outlined),
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: Column(children: [
        if (_showFilters)
          Flexible(
            flex: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .45),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Montant min'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _max,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Montant max'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    ActionChip(
                      avatar: const Icon(Icons.date_range_rounded, size: 18),
                      label: Text(_range == null ? 'Toutes les dates' : '${shortDate(_range!.start)} – ${shortDate(_range!.end)}'),
                      onPressed: () async {
                        final r = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100));
                        setState(() => _range = r);
                      },
                    ),
                    for (final s in TxStatus.values)
                      FilterChip(
                        label: Text(s == TxStatus.paid ? 'Payées' : 'Prévues'),
                        selected: _status == s,
                        onSelected: (v) => setState(() => _status = v ? s : null),
                      ),
                    for (final ty in TxType.values)
                      FilterChip(
                        label: Text(ty == TxType.expense ? 'Dépenses' : 'Revenus'),
                        selected: _type == ty,
                        onSelected: (v) => setState(() => _type = v ? ty : null),
                      ),
                  ]),
                  const SectionTitle('Comptes'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final a in accs)
                      FilterChip(
                        label: Text(a.name),
                        selected: _accs.contains(a.id),
                        onSelected: (v) => setState(() => v ? _accs.add(a.id) : _accs.remove(a.id)),
                      ),
                  ]),
                  const SectionTitle('Catégories'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in cats)
                      FilterChip(
                        avatar: CategoryAvatar(category: c, size: 20),
                        label: Text(c.name),
                        selected: _cats.contains(c.id),
                        onSelected: (v) => setState(() => v ? _cats.add(c.id) : _cats.remove(c.id)),
                      ),
                  ]),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
          ),
        Expanded(
          child: StreamBuilder<List<TxView>>(
            stream: ref.watch(repositoryProvider).watchTransactions(_filter),
            builder: (c, snap) {
              final rows = snap.data ?? const <TxView>[];
              return TxList(
                rows: rows,
                header: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('${rows.length} résultat${rows.length > 1 ? 's' : ''}'),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
