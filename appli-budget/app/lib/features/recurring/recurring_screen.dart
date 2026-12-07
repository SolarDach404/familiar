import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/planning.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';
import 'notifications.dart';

final _rulesProvider = StreamProvider<List<RecurringRule>>((ref) => ref.watch(planningProvider).watchRules());

/// Paiements récurrents : automatiques, ou rappel à confirmer (notification + « marquer payée »).
class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(_rulesProvider).value ?? const <RecurringRule>[];
    final accounts = {for (final a in ref.watch(allAccountsProvider).value ?? const <Account>[]) a.id: a};
    final cats = {for (final c in ref.watch(categoriesProvider).value ?? const <Category>[]) c.id: c};
    return Scaffold(
      appBar: AppBar(title: const Text('Paiements récurrents')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouveau'),
      ),
      body: rules.isEmpty
          ? const EmptyState(icon: Icons.repeat_rounded, text: 'Aucun paiement récurrent (loyer, abonnement, salaire…).')
          : ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
              for (final r in rules)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.all(4),
                    onTap: () => _edit(context, ref, rule: r),
                    child: ListTile(
                      leading: CategoryAvatar(category: cats[r.categoryId], size: 38),
                      title: Text(r.note.isNotEmpty ? r.note : (cats[r.categoryId]?.name ?? 'Sans catégorie')),
                      subtitle: Text('${describeFrequency(r)} · ${r.mode == RecurringMode.auto ? 'automatique' : 'à confirmer'}'
                          ' · ${accounts[r.accountId]?.name ?? ''}${r.enabled ? '' : ' · en pause'}'),
                      trailing: MoneyText(
                        Money(r.type == TxType.expense ? -r.amount : r.amount, accounts[r.accountId]?.currency ?? 'EUR'),
                        colored: true,
                      ),
                    ),
                  ),
                ),
            ]),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, {RecurringRule? rule}) async {
    final accounts = ref.read(accountsProvider).value ?? const <Account>[];
    if (accounts.isEmpty) {
      toast(context, "Crée d'abord un compte");
      return;
    }
    final cats = ref.read(categoriesProvider).value ?? const <Category>[];
    var type = rule?.type ?? TxType.expense;
    var account = rule?.accountId ?? accounts.first.id;
    var category = rule?.categoryId;
    var freq = rule?.frequency ?? Frequency.month;
    var every = rule?.every ?? 1;
    var mode = rule?.mode ?? RecurringMode.remind;
    var start = rule == null ? today() : parseDay(rule.startDay);
    DateTime? end = rule?.endDay == null ? null : parseDay(rule!.endDay!);
    var time = rule?.time ?? '09:00';
    var enabled = rule?.enabled ?? true;
    final amount = TextEditingController(text: rule == null ? '' : format(Money(rule.amount, 'EUR'), symbol: false).trim());
    final note = TextEditingController(text: rule?.note ?? '');
    const freqLabels = {Frequency.day: 'jour(s)', Frequency.week: 'semaine(s)', Frequency.month: 'mois', Frequency.year: 'an(s)'};

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SegmentedButton<TxType>(
                  segments: const [
                    ButtonSegment(value: TxType.expense, label: Text('Dépense')),
                    ButtonSegment(value: TxType.income, label: Text('Revenu')),
                  ],
                  selected: {type},
                  onSelectionChanged: (v) => set(() {
                    type = v.first;
                    category = null;
                  }),
                ),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Montant'),
                ),
                TextField(controller: note, decoration: const InputDecoration(labelText: 'Libellé (ex. Loyer)')),
                DropdownButtonFormField<int>(
                  initialValue: account,
                  decoration: const InputDecoration(labelText: 'Compte'),
                  items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.name))],
                  onChanged: (v) => set(() => account = v ?? account),
                ),
                DropdownButtonFormField<int?>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Sans catégorie')),
                    for (final x in cats.where((x) => x.type == type && !x.archived))
                      DropdownMenuItem(value: x.id, child: Text(x.parentId == null ? x.name : '› ${x.name}')),
                  ],
                  onChanged: (v) => set(() => category = v),
                ),
                Row(children: [
                  const Text('Tous les '),
                  SizedBox(
                    width: 56,
                    child: TextFormField(
                      initialValue: '$every',
                      keyboardType: TextInputType.number,
                      onChanged: (v) => every = (int.tryParse(v) ?? 1).clamp(1, 999),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButton<Frequency>(
                      value: freq,
                      isExpanded: true,
                      items: [for (final f in Frequency.values) DropdownMenuItem(value: f, child: Text(freqLabels[f]!))],
                      onChanged: (v) => set(() => freq = v ?? freq),
                    ),
                  ),
                ]),
                SegmentedButton<RecurringMode>(
                  segments: const [
                    ButtonSegment(value: RecurringMode.auto, label: Text('Automatique')),
                    ButtonSegment(value: RecurringMode.remind, label: Text('Rappel à confirmer')),
                  ],
                  selected: {mode},
                  onSelectionChanged: (v) => set(() => mode = v.first),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Début : ${longDate(start)}'),
                  onTap: () async {
                    final d = await showDatePicker(context: c, initialDate: start, firstDate: DateTime(2000), lastDate: DateTime(2100));
                    if (d != null) set(() => start = d);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(end == null ? 'Sans fin' : 'Fin : ${longDate(end!)}'),
                  trailing: end == null
                      ? null
                      : IconButton(tooltip: 'Retirer la fin', icon: const Icon(Icons.clear_rounded), onPressed: () => set(() => end = null)),
                  onTap: () async {
                    final d = await showDatePicker(context: c, initialDate: end ?? start, firstDate: start, lastDate: DateTime(2100));
                    if (d != null) set(() => end = d);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Heure du rappel : $time'),
                  onTap: () async {
                    final p = time.split(':');
                    final tod = await showTimePicker(
                        context: c, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
                    if (tod != null) {
                      set(() => time = '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}');
                    }
                  },
                ),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Actif'), value: enabled, onChanged: (v) => set(() => enabled = v)),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: const Text('Enregistrer')),
                if (rule != null) TextButton(onPressed: () => Navigator.pop(c, 'delete'), child: const Text('Supprimer')),
              ]),
            ),
          ),
        );
      }),
    );
    final plan = ref.read(planningProvider);
    if (result == 'delete' && rule != null) {
      await plan.deleteRule(rule.id);
      await Notifications.instance.cancel(Notifications.recurringBase + 1 + rule.id);
      return;
    }
    if (result != 'save') return;
    int cents;
    try {
      cents = parseCents(amount.text);
      if (cents <= 0) throw const FormatException();
    } on FormatException {
      if (context.mounted) toast(context, 'Montant invalide');
      return;
    }
    if (rule == null) {
      // Début dans le passé : faut-il créer aussi les échéances déjà passées ?
      String? skipUntil;
      final yesterday = addDays(today(), -1);
      if (start.isBefore(today()) && context.mounted) {
        final draft = RecurringRule(
            id: 0, type: type, accountId: account, amount: cents, note: '', frequency: freq, every: every,
            startDay: dayKey(start), endDay: end == null ? null : dayKey(end!), time: time, mode: mode, enabled: true);
        final past = occurrences(draft, start, yesterday).length;
        if (past > 0) {
          final backfill = await confirm(context, 'Échéances passées',
              'Ce paiement aurait déjà eu lieu $past fois depuis le ${longDate(start)}. Les ajouter aussi ?',
              ok: 'Oui, les ajouter', cancel: 'Non, à partir d\'aujourd\'hui');
          if (!backfill) skipUntil = dayKey(yesterday);
        }
      }
      await plan.addRule(RecurringRulesCompanion.insert(
        lastDoneDay: Value(skipUntil),
        type: type,
        accountId: account,
        categoryId: Value(category),
        amount: cents,
        note: Value(note.text.trim()),
        frequency: freq,
        every: Value(every),
        startDay: dayKey(start),
        endDay: Value(end == null ? null : dayKey(end!)),
        time: Value(time),
        mode: mode,
        enabled: Value(enabled),
      ));
    } else {
      await plan.updateRule(rule.copyWith(
        type: type,
        accountId: account,
        categoryId: Value(category),
        amount: cents,
        note: note.text.trim(),
        frequency: freq,
        every: every,
        startDay: dayKey(start),
        endDay: Value(end == null ? null : dayKey(end!)),
        time: time,
        mode: mode,
        enabled: enabled,
      ));
    }
    await plan.materializeDue(DateTime.now());
  }
}
