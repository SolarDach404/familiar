import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../common/widgets.dart';

/// Virement entre deux comptes, y compris entre deux devises (montant reçu proposé avec le taux).
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});
  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  int? _from, _to;
  final _amount = TextEditingController(), _received = TextEditingController(), _note = TextEditingController();
  DateTime _day = today();

  @override
  void dispose() {
    _amount.dispose();
    _received.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _suggestReceived(Account from, Account to) async {
    if (from.currency == to.currency) return;
    try {
      final cents = parseCents(_amount.text);
      final r = await ref.read(repositoryProvider).rate(from.currency, to.currency);
      if (r != null) _received.text = format(Money(r.apply(cents), to.currency), symbol: false).trim();
    } on FormatException {
      return;
    }
  }

  Future<void> _save(List<Account> accounts) async {
    final from = accounts.where((a) => a.id == _from).firstOrNull;
    final to = accounts.where((a) => a.id == _to).firstOrNull;
    if (from == null || to == null || from.id == to.id) {
      toast(context, 'Choisis deux comptes différents');
      return;
    }
    try {
      final cents = parseCents(_amount.text);
      final received = from.currency == to.currency ? cents : parseCents(_received.text);
      if (cents <= 0 || received <= 0) throw const FormatException();
      await ref.read(repositoryProvider).addTransfer(
            from: from, to: to, fromAmount: cents, toAmount: received, day: dayKey(_day), note: _note.text.trim());
      if (mounted) Navigator.pop(context, true);
    } on FormatException {
      if (mounted) toast(context, 'Montant invalide');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final from = accounts.where((a) => a.id == _from).firstOrNull;
    final to = accounts.where((a) => a.id == _to).firstOrNull;
    final multi = from != null && to != null && from.currency != to.currency;
    return Scaffold(
      appBar: AppBar(title: const Text('Virement')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        DropdownButtonFormField<int>(
          initialValue: _from,
          decoration: const InputDecoration(labelText: 'Depuis le compte'),
          items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currency})'))],
          onChanged: (v) => setState(() => _from = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _to,
          decoration: const InputDecoration(labelText: 'Vers le compte'),
          items: [for (final a in accounts) DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currency})'))],
          onChanged: (v) => setState(() => _to = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Montant envoyé', suffixText: from?.currency),
          onChanged: (_) {
            if (multi) _suggestReceived(from, to);
          },
        ),
        if (multi) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _received,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Montant reçu', suffixText: to.currency, helperText: 'Proposé avec le taux enregistré'),
          ),
        ],
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_rounded),
          title: Text(longDate(_day)),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2000), lastDate: DateTime(2100));
            if (d != null) setState(() => _day = d);
          },
        ),
        TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note')),
        const SizedBox(height: 24),
        FilledButton.icon(onPressed: () => _save(accounts), icon: const Icon(Icons.check_rounded), label: const Text('Enregistrer')),
      ]),
    );
  }
}
