import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/icon_catalog.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';

final _recentTransfers = dbQuery((r) => r.transfers());

/// Virement entre deux comptes, y compris de devises différentes.
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});
  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  int? editId;
  Account? from, to;
  final sent = TextEditingController();
  final received = TextEditingController();
  final note = TextEditingController();
  DateTime date = dateOnly(DateTime.now());

  bool get multi => from != null && to != null && from!.currency != to!.currency;

  Future<void> _autoReceived() async {
    if (!multi) return;
    final v = parseCents(sent.text);
    if (v == null) return;
    final rates = await ref.read(repoProvider).rateTable();
    final r = rates.rate(from!.currency, to!.currency);
    if (r != null) setState(() => received.text = centsToInput(convertCents(v, r)));
  }

  Future<void> _save() async {
    final v = parseCents(sent.text);
    if (from == null || to == null || v == null || v <= 0) {
      toast(context, 'Choisis les deux comptes et un montant');
      return;
    }
    if (from!.id == to!.id) {
      toast(context, 'Choisis deux comptes différents');
      return;
    }
    final r = multi ? parseCents(received.text) : v;
    if (r == null || r <= 0) {
      toast(context, 'Indique le montant reçu');
      return;
    }
    await ref.read(repoProvider).saveTransfer(TransfersCompanion(
          id: editId == null ? const Value.absent() : Value(editId!),
          fromAccountId: Value(from!.id),
          toAccountId: Value(to!.id),
          fromAmount: Value(v),
          toAmount: Value(r),
          fromCurrency: Value(from!.currency),
          toCurrency: Value(to!.currency),
          date: Value(date),
          note: Value(note.text.trim()),
        ));
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    final accs = (ref.watch(accountsProvider).value ?? []).map((b) => b.account).toList();
    final recent = ref.watch(_recentTransfers).value ?? [];
    Widget accChip(String label, Account? a, void Function(Account) set) => ActionChip(
          avatar: Icon(a == null ? Icons.account_balance_wallet_outlined : iconFor(a.icon), size: 18),
          label: Text(a == null ? label : '${a.name} (${a.currency})'),
          onPressed: () async {
            final p = await pickAccount(context, accs, selected: a?.id);
            if (p != null) {
              setState(() => set(p));
              _autoReceived();
            }
          },
        );
    return AppPage(
      title: editId == null ? 'Virement' : 'Modifier le virement',
      actions: [
        if (editId != null)
          IconButton(
            tooltip: 'Supprimer',
            icon: Icon(Icons.delete_outline_rounded, color: s.danger),
            onPressed: () async {
              if (await confirm(context, 'Supprimer ce virement ?', '', ok: 'Supprimer', danger: true)) {
                await ref.read(repoProvider).deleteTransfer(editId!);
                if (context.mounted) context.pop();
              }
            },
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassCard(
            hero: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('DE', style: Theme.of(context).textTheme.labelSmall),
              Align(alignment: Alignment.centerLeft, child: accChip('Compte débité', from, (a) => from = a)),
              Center(
                child: IconButton(
                  tooltip: 'Inverser',
                  icon: Icon(Icons.swap_vert_rounded, color: s.accent),
                  onPressed: () => setState(() {
                    final t = from;
                    from = to;
                    to = t;
                  }),
                ),
              ),
              Text('VERS', style: Theme.of(context).textTheme.labelSmall),
              Align(alignment: Alignment.centerLeft, child: accChip('Compte crédité', to, (a) => to = a)),
              const SizedBox(height: 16),
              TextField(
                controller: sent,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: multi ? 'Montant envoyé' : 'Montant', suffixText: from?.currency),
                onChanged: (_) => _autoReceived(),
              ),
              if (multi) ...[
                const SizedBox(height: 12),
                AmountField(controller: received, label: 'Montant reçu', suffix: to?.currency),
                Text('Calculé avec le taux connu ; modifie-le si ta banque a appliqué un autre taux.',
                    style: TextStyle(color: s.mute, fontSize: 12)),
              ],
              const SizedBox(height: 12),
              Row(children: [
                ActionChip(
                  avatar: const Icon(Icons.event_rounded, size: 18),
                  label: Text(formatShortDate(date)),
                  onPressed: () async {
                    final d = await showDatePicker(
                        context: context, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2100), locale: const Locale('fr'));
                    if (d != null) setState(() => date = d);
                  },
                ),
              ]),
              const SizedBox(height: 12),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
              const SizedBox(height: 16),
              FilledButton(onPressed: _save, child: const Text('Enregistrer le virement')),
            ]),
          ),
          if (recent.isNotEmpty) ...[
            const SectionLabel('Derniers virements'),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final (t, fa, ta) in recent.take(15))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.swap_horiz_rounded, color: s.accent),
                    title: Text('${fa.name} → ${ta.name}'),
                    subtitle: Text([formatShortDate(t.date), if (t.note.isNotEmpty) t.note].join(' · ')),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      AmountText(t.fromAmount, t.fromCurrency),
                      if (t.fromCurrency != t.toCurrency)
                        Text(formatMoney(t.toAmount, t.toCurrency), style: TextStyle(color: s.mute, fontSize: 11)),
                    ]),
                    onTap: () => setState(() {
                      editId = t.id;
                      from = fa;
                      to = ta;
                      sent.text = centsToInput(t.fromAmount);
                      received.text = centsToInput(t.toAmount);
                      note.text = t.note;
                      date = t.date;
                    }),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
