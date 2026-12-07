import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/money.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';
import '../reports/stats.dart' show openingBalanceNote;

/// Premier lancement : importer une sauvegarde AVANT de créer quoi que ce soit,
/// ou démarrer avec les catégories modèles et un premier compte.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _account = TextEditingController(text: 'Compte courant');
  final _balance = TextEditingController();
  final _currency = TextEditingController(text: 'EUR');
  bool _busy = false;

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _create();
    } catch (e) {
      if (mounted) toast(context, 'Erreur : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Catégories modèles (si aucune) + premier compte + solde de départ, en une seule transaction.
  Future<void> _create() async {
    final cur = _currency.text.trim().toUpperCase();
    final currency = RegExp(r'^[A-Z]{3}$').hasMatch(cur) ? cur : 'EUR';
    final repo = ref.read(repositoryProvider);
    await ref.read(databaseProvider).transaction(() async {
      await ref.read(categoryRepositoryProvider).seedDefaults();
      final id = await repo.addAccount(
        AccountsCompanion.insert(
          name: _account.text.trim().isEmpty ? 'Compte courant' : _account.text.trim(),
          currency: Value(currency),
          favorite: const Value(true),
        ),
      );
      var start = 0;
      try {
        if (_balance.text.trim().isNotEmpty) start = parseCents(_balance.text);
      } on FormatException {
        start = 0;
      }
      if (start != 0) {
        await repo.addTransaction(
          TransactionsCompanion.insert(
            type: start < 0 ? TxType.expense : TxType.income,
            accountId: id,
            amount: start.abs(),
            day: dayKey(today()),
            note: const Value(openingBalanceNote),
          ),
        );
      }
    });
    final n = ref.read(appSettingsProvider.notifier);
    await n.set('mainCurrency', currency);
    await n.set('onboarded', '1');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 24),
            Text('Bienvenue', style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Ton argent reste sur ce téléphone. Pas de compte, pas de pub, pas de traceur.'),
            const SizedBox(height: 24),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tu viens d\'une autre appli ?', style: t.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'Importe d\'abord ta sauvegarde : tes comptes et tes catégories seront repris tels quels.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push('/import/mmbackup'),
                        icon: const Icon(Icons.move_to_inbox_rounded),
                        label: const Text('Ancienne appli (.mmbackup)'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/backup'),
                        icon: const Icon(Icons.settings_backup_restore_rounded),
                        label: const Text('Sauvegarde .budgetbackup'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Ou partir de zéro', style: t.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _account,
                    decoration: const InputDecoration(labelText: 'Nom du premier compte'),
                  ),
                  TextField(
                    controller: _balance,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    decoration: const InputDecoration(labelText: 'Solde actuel', hintText: '0,00'),
                  ),
                  TextField(
                    controller: _currency,
                    maxLength: 3,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Devise principale'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _busy ? null : _start,
                    child: const Text('Commencer'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Des catégories toutes prêtes sont créées ; tu pourras les modifier.',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const EmptyState(icon: Icons.shield_rounded, text: 'Base de données chiffrée sur le téléphone.'),
          ],
        ),
      ),
    );
  }
}
