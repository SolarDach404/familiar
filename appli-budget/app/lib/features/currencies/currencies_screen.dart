import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import 'online_rates.dart';

final _ratesProvider = FutureProvider<List<Rate>>((ref) {
  ref.watch(dbTickProvider);
  final db = ref.watch(databaseProvider);
  return db.select(db.rates).get();
});

/// Texte d'un taux en millionièmes (1 080 000 → « 1,08 »).
String rateText(int micros) {
  final i = micros ~/ rateScale;
  var f = (micros % rateScale).toString().padLeft(6, '0').replaceAll(RegExp(r'0+$'), '');
  if (f.isEmpty) f = '0';
  return '$i,$f';
}

/// « 1,0812 » → 1 081 200 (sans passer par un double).
int? parseRate(String s) {
  final m = RegExp(r'^\s*(\d+)(?:[.,](\d{1,6}))?\s*$').firstMatch(s);
  if (m == null) return null;
  return int.parse(m.group(1)!) * rateScale + int.parse((m.group(2) ?? '').padRight(6, '0'));
}

class CurrenciesScreen extends ConsumerWidget {
  const CurrenciesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final main = ref.watch(mainCurrencyProvider).value ?? 'EUR';
    final rates = ref.watch(_ratesProvider).value ?? [];
    final used = <String>{for (final b in ref.watch(allAccountsProvider).value ?? const []) b.account.currency}..remove(main);
    final db = ref.read(databaseProvider);
    return AppPage(
      title: 'Devises',
      fab: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, main, null),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ajouter un taux'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<String>(
                initialValue: main,
                decoration: const InputDecoration(labelText: 'Devise principale (totaux et rapports)'),
                items: [for (final c in {main, ...commonCurrencies}) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => v == null ? null : db.putSetting('mainCurrency', v),
              ),
              if (used.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Devises de tes comptes : ${used.join(', ')}', style: TextStyle(color: s.mute, fontSize: 12)),
              ],
            ]),
          ),
          const SectionLabel('Taux de change'),
          if (rates.isEmpty)
            const GlassCard(child: EmptyState('Aucun taux. Ajoute-en un pour convertir les comptes en devise étrangère.', icon: Icons.currency_exchange_rounded)),
          if (rates.isNotEmpty)
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(children: [
                for (final r in rates)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('1 ${r.fromCurrency} = ${rateText(r.rateMicros)} ${r.toCurrency}'),
                    subtitle: Text('${r.manual ? 'manuel' : 'en ligne (BCE)'} · ${r.updated.toLocal().toString().substring(0, 16)}'),
                    trailing: IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => (db.delete(db.rates)
                            ..where((x) => x.fromCurrency.equals(r.fromCurrency) & x.toCurrency.equals(r.toCurrency)))
                          .go(),
                    ),
                    onTap: () => _edit(context, ref, main, r),
                  ),
              ]),
            ),
          const SectionLabel('Taux en ligne'),
          GlassCard(
            child: onlineFlavor
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Récupère les taux du jour de la Banque centrale européenne (api.frankfurter.dev). '
                        'Seuls les codes devise sont envoyés.', style: TextStyle(color: s.mute)),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      icon: const Icon(Icons.cloud_download_rounded),
                      label: const Text('Mettre à jour les taux'),
                      onPressed: used.isEmpty
                          ? null
                          : () async {
                              try {
                                final got = await fetchRates(main, used.toList());
                                final repo = ref.read(repoProvider);
                                for (final e in got.entries) {
                                  await repo.setRate(main, e.key, e.value, manual: false);
                                }
                                if (context.mounted) toast(context, '${got.length} taux mis à jour');
                              } catch (e) {
                                if (context.mounted) toast(context, 'Échec : $e');
                              }
                            },
                    ),
                  ])
                : Text('Cette version est hors ligne : elle n\'a pas le droit d\'aller sur Internet. '
                    'Installe la version « online » pour récupérer les taux automatiquement.',
                    style: TextStyle(color: s.mute)),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, String main, Rate? r) async {
    var from = r?.fromCurrency ?? main;
    var to = r?.toCurrency ?? (main == 'USD' ? 'EUR' : 'USD');
    final ctl = TextEditingController(text: r == null ? '' : rateText(r.rateMicros));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Taux de change'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Text('1 '),
              DropdownButton<String>(
                value: from,
                items: [for (final x in {from, ...commonCurrencies}) DropdownMenuItem(value: x, child: Text(x))],
                onChanged: (v) => set(() => from = v ?? from),
              ),
              const Text('  =  '),
              Expanded(child: TextField(controller: ctl, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 6),
              DropdownButton<String>(
                value: to,
                items: [for (final x in {to, ...commonCurrencies}) DropdownMenuItem(value: x, child: Text(x))],
                onChanged: (v) => set(() => to = v ?? to),
              ),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
    final v = parseRate(ctl.text);
    if (ok != true) return;
    if (v == null || v == 0 || from == to) {
      if (context.mounted) toast(context, 'Taux invalide');
      return;
    }
    await ref.read(repoProvider).setRate(from, to, v);
  }
}
