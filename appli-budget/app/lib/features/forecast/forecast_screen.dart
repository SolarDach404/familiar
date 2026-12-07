import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';

final _forecastProvider = FutureProvider.family<(Money, Map<int, int>), String>((ref, day) async {
  ref.watch(balancesProvider);
  final plan = ref.watch(planningProvider);
  final at = parseDay(day);
  final per = await plan.forecastBalances(at);
  final total = await ref.watch(repositoryProvider).total(ref.watch(mainCurrencyProvider), balancesById: per);
  return (total, per);
});

/// Prévision du solde à une date future (réel + prévues + récurrences).
class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({super.key});
  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen> {
  DateTime _at = addMonths(today(), 1);

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(_forecastProvider(dayKey(_at)));
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Prévision')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (l, d) in [
            ('Fin du mois', DateTime(today().year, today().month + 1, 0)),
            ('Dans 1 mois', addMonths(today(), 1)),
            ('Dans 3 mois', addMonths(today(), 3)),
            ('Dans 1 an', addMonths(today(), 12)),
          ])
            ChoiceChip(label: Text(l), selected: _at == d, onSelected: (_) => setState(() => _at = d)),
          ActionChip(
            avatar: const Icon(Icons.event_rounded, size: 18),
            label: const Text('Autre date'),
            onPressed: () async {
              final d = await showDatePicker(context: context, initialDate: _at, firstDate: today(), lastDate: DateTime(2100));
              if (d != null) setState(() => _at = d);
            },
          ),
        ]),
        const SizedBox(height: 16),
        GlassCard(
          child: f.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('$e'),
            data: (v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Solde prévu le ${longDate(_at)}', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              MoneyText(v.$1, colored: true, style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
              const Divider(height: 24),
              for (final a in accounts)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Text(a.name)),
                    MoneyText(Money(v.$2[a.id] ?? 0, a.currency)),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Compte : le solde réel d\'aujourd\'hui, les opérations prévues jusqu\'à cette date, '
          'et les paiements récurrents à venir.',
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}
