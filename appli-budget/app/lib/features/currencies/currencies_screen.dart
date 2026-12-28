import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../common/widgets.dart';
import 'online_rates.dart';

final _ratesProvider = StreamProvider<List<RateRow>>((ref) => ref.watch(repositoryProvider).watchRates());

/// Devise principale, taux manuels, et (version online seulement) taux BCE sur demande.
class CurrenciesScreen extends ConsumerWidget {
  const CurrenciesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final main = ref.watch(mainCurrencyProvider);
    final rates = ref.watch(_ratesProvider).value ?? const <RateRow>[];
    final settings = ref.watch(appSettingsProvider);
    final online = settings['rates.online'] == '1';
    return Scaffold(
      appBar: AppBar(title: const Text('Devises')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRate(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Taux manuel'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
        ListTile(
          leading: const Icon(Icons.euro_rounded),
          title: const Text('Devise principale'),
          subtitle: const Text('Totaux, rapports et budgets'),
          trailing: Text(main, style: Theme.of(context).textTheme.titleMedium),
          onTap: () async {
            final v = await _ask(context, 'Devise principale', main);
            if (v != null && isCurrencyCode(v)) await ref.read(appSettingsProvider.notifier).set('mainCurrency', v);
          },
        ),
        if (onlineFlavor) ...[
          SwitchListTile(
            title: const Text('Taux en ligne (BCE)'),
            subtitle: const Text('Désactivé par défaut. Envoie seulement des codes devise à api.frankfurter.app.'),
            value: online,
            onChanged: (v) => ref.read(appSettingsProvider.notifier).set('rates.online', v ? '1' : '0'),
          ),
          if (online)
            ListTile(
              leading: const Icon(Icons.cloud_download_rounded),
              title: const Text('Mettre à jour les taux maintenant'),
              onTap: () async {
                final accs = await ref.read(repositoryProvider).accounts();
                final wanted = {...accs.map((a) => a.currency), ...rates.map((r) => r.toCurrency)};
                try {
                  final got = await fetchEcbRates(main, wanted);
                  for (final e in got.entries) {
                    await ref.read(repositoryProvider).setRate(main, e.key, e.value, source: 'ecb');
                  }
                  if (context.mounted) toast(context, '${got.length} taux mis à jour');
                } catch (e) {
                  if (context.mounted) toast(context, 'Échec : $e');
                }
              },
            ),
        ] else
          const ListTile(
            leading: Icon(Icons.wifi_off_rounded),
            title: Text('Version hors ligne'),
            subtitle: Text("Cette version n'a pas accès à Internet : les taux se saisissent à la main."),
          ),
        const SectionTitle('Taux enregistrés'),
        if (rates.isEmpty) const EmptyState(icon: Icons.currency_exchange_rounded, text: 'Aucun taux'),
        for (final r in rates)
          ListTile(
            title: Text('1 ${r.fromCurrency} = ${Rate(r.rateE8)} ${r.toCurrency}'),
            subtitle: Text(r.source == 'ecb' ? 'BCE' : 'manuel'),
            onTap: () => _editRate(context, ref, row: r),
            trailing: IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => ref.read(repositoryProvider).deleteRate(r.fromCurrency, r.toCurrency),
            ),
          ),
      ]),
    );
  }

  Future<String?> _ask(BuildContext context, String title, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, maxLength: 3, textCapitalization: TextCapitalization.characters),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim().toUpperCase()), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _editRate(BuildContext context, WidgetRef ref, {RateRow? row}) async {
    final from = TextEditingController(text: row?.fromCurrency ?? ref.read(mainCurrencyProvider));
    final to = TextEditingController(text: row?.toCurrency ?? '');
    final value = TextEditingController(text: row == null ? '' : '${Rate(row.rateE8)}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Taux de change'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('1 '),
            Expanded(child: TextField(controller: from, maxLength: 3, textCapitalization: TextCapitalization.characters)),
            const Text(' = '),
            Expanded(
              child: TextField(controller: value, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            ),
            const SizedBox(width: 6),
            Expanded(child: TextField(controller: to, maxLength: 3, textCapitalization: TextCapitalization.characters)),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final f = from.text.trim().toUpperCase(), t = to.text.trim().toUpperCase();
      if (!isCurrencyCode(f) || !isCurrencyCode(t) || f == t) throw const FormatException();
      await ref.read(repositoryProvider).setRate(f, t, Rate.parse(value.text));
    } on FormatException {
      if (context.mounted) toast(context, 'Taux invalide');
    }
  }
}
