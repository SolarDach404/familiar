import 'package:drift/drift.dart' show Value, OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/upkeep.dart';
import '../../data/db.dart';
import '../../data/repo.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';

final _rulesProvider = FutureProvider<List<RecurringRule>>((ref) {
  ref.watch(dbTickProvider);
  final db = ref.watch(databaseProvider);
  return (db.select(db.recurringRules)..orderBy([(r) => OrderingTerm(expression: r.nextDate)])).get();
});

final _plannedProvider = dbQuery((r) => r.transactions(status: TxStatus.planned));

String frequencyLabel(Frequency f, int n) => switch (f) {
      Frequency.day => n == 1 ? 'Chaque jour' : 'Tous les $n jours',
      Frequency.week => n == 1 ? 'Chaque semaine' : 'Toutes les $n semaines',
      Frequency.month => n == 1 ? 'Chaque mois' : 'Tous les $n mois',
      Frequency.year => n == 1 ? 'Chaque année' : 'Tous les $n ans',
    };

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final rules = ref.watch(_rulesProvider).value ?? [];
    final planned = ref.watch(_plannedProvider).value ?? [];
    final accs = {for (final b in ref.watch(allAccountsProvider).value ?? <AccountBalance>[]) b.account.id: b.account};
    final cats = {for (final c in ref.watch(categoriesProvider).value ?? <Category>[]) c.id: c};
    return AppPage(
      title: 'Récurrences et prévues',
      fab: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouvelle récurrence'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          const SectionLabel('À confirmer / prévues'),
          if (planned.isEmpty)
            const GlassCard(child: EmptyState('Aucune opération prévue.', icon: Icons.event_available_rounded))
          else
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final v in planned)
                  Row(children: [
                    Expanded(child: TxTile(v, showDate: true, onTap: () => context.push('/edit/${v.tx.id}'))),
                    IconButton(
                      tooltip: 'Marquer payée',
                      icon: Icon(Icons.check_circle_outline_rounded, color: s.ok),
                      onPressed: () => ref.read(repoProvider).markPaid(v.tx.id),
                    ),
                  ]),
              ]),
            ),
          const SectionLabel('Paiements récurrents'),
          if (rules.isEmpty)
            const GlassCard(child: EmptyState('Aucune récurrence. Ajoute ton loyer, tes abonnements…', icon: Icons.autorenew_rounded))
          else
            for (final r in rules)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  onTap: () => _edit(context, r),
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    IconBadge(
                        icon: r.categoryId == null ? Icons.autorenew_rounded : iconFor(cats[r.categoryId]?.icon ?? 'other'),
                        color: Color(cats[r.categoryId]?.color ?? s.accent.toARGB32())),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.note.isNotEmpty ? r.note : (cats[r.categoryId]?.name ?? 'Récurrence'),
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                            '${frequencyLabel(r.frequency, r.interval)} · ${r.mode == RecurringMode.auto ? 'automatique' : 'à confirmer'}'
                            '${r.active ? ' · prochaine : ${formatShortDate(r.nextDate)}' : ' · terminée'}',
                            style: TextStyle(color: s.mute, fontSize: 12)),
                      ]),
                    ),
                    AmountText(r.type == TxType.income ? r.amount : -r.amount, accs[r.accountId]?.currency ?? 'EUR',
                        colored: true, showSign: true),
                  ]),
                ),
              ),
        ],
      ),
    );
  }

  void _edit(BuildContext context, [RecurringRule? r]) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: _RuleEditor(r),
        ),
      );
}

class _RuleEditor extends ConsumerStatefulWidget {
  const _RuleEditor(this.r);
  final RecurringRule? r;
  @override
  ConsumerState<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends ConsumerState<_RuleEditor> {
  late final r = widget.r;
  late TxType type = r?.type ?? TxType.expense;
  late final amount = TextEditingController(text: r == null ? '' : centsToInput(r!.amount));
  late final note = TextEditingController(text: r?.note ?? '');
  late int? accountId = r?.accountId;
  late int? categoryId = r?.categoryId;
  late Frequency freq = r?.frequency ?? Frequency.month;
  late int interval = r?.interval ?? 1;
  late DateTime start = r?.nextDate ?? dateOnly(DateTime.now());
  late DateTime? end = r?.endDate;
  late TimeOfDay time = TimeOfDay(hour: r?.hour ?? 9, minute: r?.minute ?? 0);
  late RecurringMode mode = r?.mode ?? RecurringMode.remind;
  late bool active = r?.active ?? true;
  bool saving = false;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final accs = (ref.watch(allAccountsProvider).value ?? [])
        .map((b) => b.account)
        // Le compte déjà choisi reste proposé même s'il est archivé.
        .where((a) => !a.archived || a.id == r?.accountId)
        .toList();
    accountId ??= (accs.where((a) => a.favorite).firstOrNull ?? accs.firstOrNull)?.id;
    final cats = (ref.watch(categoriesProvider).value ?? []).where((c) => c.type == type && (!c.archived || c.id == r?.categoryId)).toList();
    final acc = accs.where((a) => a.id == accountId).firstOrNull;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(r == null ? 'Nouvelle récurrence' : 'Modifier la récurrence', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<TxType>(
            segments: const [
              ButtonSegment(value: TxType.expense, label: Text('Dépense')),
              ButtonSegment(value: TxType.income, label: Text('Revenu')),
            ],
            selected: {type},
            onSelectionChanged: (v) => setState(() {
              type = v.first;
              categoryId = null;
            }),
          ),
          const SizedBox(height: 12),
          AmountField(controller: amount, suffix: acc?.currency),
          const SizedBox(height: 12),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Libellé (ex. Loyer, Netflix)')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: accountId,
            decoration: const InputDecoration(labelText: 'Compte'),
            items: [for (final a in accs) DropdownMenuItem(value: a.id, child: Text(a.name))],
            onChanged: (v) => setState(() => accountId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: categoryId,
            decoration: const InputDecoration(labelText: 'Catégorie'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Sans catégorie')),
              for (final c in cats) DropdownMenuItem(value: c.id, child: Text(c.parentId == null ? c.name : '  › ${c.name}')),
            ],
            onChanged: (v) => setState(() => categoryId = v),
          ),
          const SectionLabel('Fréquence'),
          Row(children: [
            SizedBox(
              width: 90,
              child: DropdownButtonFormField<int>(
                initialValue: interval,
                decoration: const InputDecoration(labelText: 'Tous les'),
                items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                onChanged: (v) => setState(() => interval = v ?? 1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SegmentedButton<Frequency>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: Frequency.day, label: Text('jour')),
                  ButtonSegment(value: Frequency.week, label: Text('sem.')),
                  ButtonSegment(value: Frequency.month, label: Text('mois')),
                  ButtonSegment(value: Frequency.year, label: Text('an')),
                ],
                selected: {freq},
                onSelectionChanged: (v) => setState(() => freq = v.first),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ActionChip(
              avatar: const Icon(Icons.play_arrow_rounded, size: 18),
              label: Text('Prochaine : ${formatShortDate(start)}'),
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime(2000), lastDate: DateTime(2100), locale: const Locale('fr'));
                if (d == null) return;
                setState(() {
                  start = d;
                  if (end != null && end!.isBefore(d)) end = null;
                });
              },
            ),
            InputChip(
              avatar: const Icon(Icons.stop_rounded, size: 18),
              deleteButtonTooltipMessage: 'Sans fin',
              onDeleted: end == null ? null : () => setState(() => end = null),
              label: Text(end == null ? 'Sans fin' : 'Fin : ${formatShortDate(end!)}'),
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: end == null || end!.isBefore(start) ? start : end!, firstDate: start, lastDate: DateTime(2100), locale: const Locale('fr'));
                if (d != null) setState(() => end = d);
              },
            ),
            ActionChip(
              avatar: const Icon(Icons.schedule_rounded, size: 18),
              label: Text('Rappel à ${time.format(context)}'),
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: time);
                if (t != null) setState(() => time = t);
              },
            ),
          ]),
          const SectionLabel('Mode'),
          RadioGroup<RecurringMode>(
            groupValue: mode,
            onChanged: (v) => setState(() => mode = v ?? mode),
            child: const Column(children: [
              RadioListTile(value: RecurringMode.remind, title: Text('Rappel à confirmer'),
                  subtitle: Text('Une opération « prévue » apparaît ; tu la marques payée.')),
              RadioListTile(value: RecurringMode.auto, title: Text('Automatique'),
                  subtitle: Text("L'opération est ajoutée toute seule le jour venu.")),
            ]),
          ),
          if (r != null) SwitchListTile(value: active, onChanged: (v) => setState(() => active = v), title: const Text('Active')),
          const SizedBox(height: 12),
          FilledButton(onPressed: saving ? null : _save, child: const Text('Enregistrer')),
          if (r != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: s.danger),
              onPressed: () async {
                if (!await confirm(context, 'Supprimer cette récurrence ?',
                    'Les opérations déjà créées restent.', ok: 'Supprimer', danger: true)) {
                  return;
                }
                await ref.read(repoProvider).deleteRule(r!.id);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Supprimer la récurrence'),
            ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final a = parseCents(amount.text);
    if (a == null || a <= 0 || accountId == null) {
      toast(context, 'Indique un montant et un compte');
      return;
    }
    setState(() => saving = true);
    final db = ref.read(databaseProvider);
    final comp = RecurringRulesCompanion(
      type: Value(type),
      accountId: Value(accountId!),
      categoryId: Value(categoryId),
      amount: Value(a),
      note: Value(note.text.trim()),
      frequency: Value(freq),
      interval: Value(interval),
      // Date modifiée : elle devient la nouvelle référence (« tous les 15 »
      // au lieu de l'ancien « tous les 31 »).
      startDate: Value(r == null || start != r!.nextDate ? start : r!.startDate),
      endDate: Value(end),
      hour: Value(time.hour),
      minute: Value(time.minute),
      mode: Value(mode),
      nextDate: Value(start),
      active: Value(active),
    );
    if (r == null) {
      await db.into(db.recurringRules).insert(comp);
    } else {
      await (db.update(db.recurringRules)..where((x) => x.id.equals(r!.id))).write(comp);
    }
    await runUpkeep(db, force: true);
    if (mounted) Navigator.pop(context);
  }
}
