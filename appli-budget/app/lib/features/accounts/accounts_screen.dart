import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../data/db.dart';
import '../../data/repo.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/tokens.dart';
import '../../theme/widgets.dart';
import '../../widgets/color_picker.dart';
import '../../widgets/common.dart';
import '../categories/category_editor.dart' show showIconPicker;

final _totalProvider = FutureProvider<(int, Set<String>, int)>((ref) async {
  ref.watch(dbTickProvider);
  final repo = ref.watch(repoProvider);
  final list = await repo.balances();
  final (t, m) = await repo.grandTotal(list);
  final (tp, _) = await repo.grandTotal(list, withPlanned: true);
  return (t, m, tp);
});

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final list = ref.watch(allAccountsProvider).value ?? [];
    final cur = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final total = ref.watch(_totalProvider).value;
    final active = list.where((b) => !b.account.archived).toList();
    final archived = list.where((b) => b.account.archived).toList();
    return AppPage(
      title: 'Comptes',
      actions: [
        IconButton(tooltip: 'Virement', icon: const Icon(Icons.swap_horiz_rounded), onPressed: () => context.push('/transfer')),
      ],
      fab: FloatingActionButton.extended(
        onPressed: () => showAccountEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouveau compte'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          GlassCard(
            hero: true,
            radius: Metrics.heroRadius,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('TOTAL', style: Theme.of(context).textTheme.labelSmall),
              GlowText(formatMoney(total?.$1 ?? 0, cur),
                  style: Theme.of(context).textTheme.headlineLarge!.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              if (total != null && total.$3 != total.$1)
                Text('Avec les opérations prévues : ${formatMoney(total.$3, cur)}', style: TextStyle(color: s.mute)),
              if (total != null && total.$2.isNotEmpty)
                Text('Pas de taux pour ${total.$2.join(', ')} (Réglages › Devises)', style: TextStyle(color: s.danger, fontSize: 12)),
              const SizedBox(height: 4),
              Text('Les comptes marqués « hors total » ne sont pas comptés.', style: TextStyle(color: s.mute, fontSize: 12)),
            ]),
          ),
          const SectionLabel('Mes comptes'),
          if (active.isEmpty) const EmptyState('Aucun compte.'),
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              final ids = active.map((b) => b.account.id).toList();
              ids.insert(to, ids.removeAt(from));
              ref.read(repoProvider).reorderAccounts([...ids, ...archived.map((b) => b.account.id)]);
            },
            children: [
              for (var i = 0; i < active.length; i++)
                Padding(
                  key: ValueKey(active[i].account.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _AccountCard(active[i], dragIndex: i),
                ),
            ],
          ),
          if (archived.isNotEmpty) ...[
            const SectionLabel('Archivés'),
            for (final b in archived) Padding(padding: const EdgeInsets.only(bottom: 10), child: _AccountCard(b)),
          ],
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.b, {this.dragIndex});
  final AccountBalance b;
  final int? dragIndex;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final a = b.account;
    return GlassCard(
      tint: s.readable(Color(a.color)),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      onTap: () => context.push('/list?account=${a.id}'),
      onLongPress: () => showAccountEditor(context, existing: a),
      child: Row(children: [
        IconBadge(icon: iconFor(a.icon), color: Color(a.color), size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(a.name, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis)),
              if (a.favorite) Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.star_rounded, size: 16, color: s.accent)),
            ]),
            Text([a.currency, if (!a.includeInTotal) 'hors total', if (b.plannedDelta != 0) 'prévu ${formatMoney(b.plannedDelta, a.currency, showSign: true)}'].join(' · '),
                style: TextStyle(color: s.mute, fontSize: 12)),
          ]),
        ),
        AmountText(b.balance, a.currency, style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
        IconButton(
          tooltip: 'Modifier ${a.name}',
          icon: const Icon(Icons.edit_rounded, size: 20),
          onPressed: () => showAccountEditor(context, existing: a),
        ),
        if (dragIndex != null)
          ReorderableDragStartListener(
            index: dragIndex!,
            child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.drag_indicator_rounded, semanticLabel: 'Déplacer')),
          ),
      ]),
    );
  }
}

Future<void> showAccountEditor(BuildContext context, {Account? existing}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: _AccountEditor(existing),
      ),
    );

class _AccountEditor extends ConsumerStatefulWidget {
  const _AccountEditor(this.existing);
  final Account? existing;
  @override
  ConsumerState<_AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends ConsumerState<_AccountEditor> {
  late final a = widget.existing;
  late final name = TextEditingController(text: a?.name ?? '');
  late final note = TextEditingController(text: a?.note ?? '');
  final initial = TextEditingController();
  late String icon = a?.icon ?? 'wallet';
  late Color color = Color(a?.color ?? categoryPalette.first.toARGB32());
  late String? currency = a?.currency;
  late bool includeInTotal = a?.includeInTotal ?? true;
  late bool favorite = a?.favorite ?? false;
  late bool archived = a?.archived ?? false;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final main = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final cur = currency ?? main;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(a == null ? 'Nouveau compte' : 'Modifier le compte', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom'), textCapitalization: TextCapitalization.sentences),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: cur,
            decoration: const InputDecoration(labelText: 'Devise'),
            items: [for (final c in {cur, ...commonCurrencies}) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: a == null ? (v) => setState(() => currency = v) : null,
          ),
          if (a == null) ...[
            const SizedBox(height: 12),
            AmountField(controller: initial, label: 'Solde de départ (facultatif)', suffix: cur, signed: true),
          ],
          const SizedBox(height: 4),
          SwitchListTile(value: includeInTotal, onChanged: (v) => setState(() => includeInTotal = v), title: const Text('Compter dans le total')),
          SwitchListTile(value: favorite, onChanged: (v) => setState(() => favorite = v), title: const Text('Compte par défaut (favori)')),
          if (a != null)
            SwitchListTile(value: archived, onChanged: (v) => setState(() => archived = v), title: const Text('Archivé')),
          const SectionLabel('Icône et couleur'),
          Row(children: [
            IconBadge(icon: iconFor(icon), color: color, size: 44),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () async {
                final k = await showIconPicker(context, icon);
                if (k != null) setState(() => icon = k);
              },
              child: const Text('Changer l\'icône'),
            ),
          ]),
          const SizedBox(height: 12),
          ColorChooser(value: color, onChanged: (c) => setState(() => color = c)),
          const SizedBox(height: 12),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
          const SizedBox(height: 20),
          FilledButton(onPressed: saving ? null : _save, child: const Text('Enregistrer')),
          if (a != null) ...[
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: s.danger),
              onPressed: () async {
                if (await confirm(context, 'Supprimer « ${a!.name} » ?',
                    'Toutes ses opérations et virements seront supprimés. Pour garder l\'historique, archive-le plutôt.',
                    ok: 'Supprimer', danger: true)) {
                  await ref.read(repoProvider).deleteAccount(a!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              child: const Text('Supprimer le compte'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (name.text.trim().isEmpty) {
      toast(context, 'Donne un nom au compte');
      return;
    }
    setState(() => saving = true);
    final repo = ref.read(repoProvider);
    final main = await repo.mainCurrency();
    final id = await repo.saveAccount(AccountsCompanion(
      id: a == null ? const Value.absent() : Value(a!.id),
      name: Value(name.text.trim()),
      currency: Value(currency ?? main),
      icon: Value(icon),
      color: Value(color.toARGB32()),
      includeInTotal: Value(includeInTotal),
      favorite: Value(favorite),
      archived: Value(archived),
      note: Value(note.text.trim()),
    ));
    // Solde de départ : une opération « Solde initial » sans catégorie.
    final init = parseCents(initial.text);
    if (a == null && init != null && init != 0) {
      await repo.saveTransaction(TransactionsCompanion.insert(
        type: init > 0 ? TxType.income : TxType.expense,
        accountId: id,
        amount: init.abs(),
        date: DateTime.now(),
        note: const Value('Solde initial'),
      ));
    }
    if (mounted) Navigator.pop(context);
  }
}
