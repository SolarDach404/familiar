import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/templates.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../backup/backup_screen.dart' show pickAndRestore;

/// Premier lancement : importer l'ancienne sauvegarde ou partir des modèles.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final db = ref.read(databaseProvider);
    return AuroraBackground(
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              Text('BIENVENUE', style: Theme.of(context).textTheme.labelSmall),
              GlowText('Ton budget, rien qu\'à toi ✦', style: Theme.of(context).textTheme.headlineLarge),
              const SizedBox(height: 12),
              Text('Pas de pub, pas de compte, pas de pistage. Tes données sont chiffrées sur ce téléphone.',
                  style: TextStyle(color: s.mute, fontSize: 16)),
              const SizedBox(height: 32),
              GlassCard(
                hero: true,
                onTap: () async {
                  await db.putSetting('onboarded', '1');
                  if (context.mounted) context.go('/');
                  if (context.mounted) context.push('/import');
                },
                child: Row(children: [
                  Icon(Icons.download_rounded, color: s.accent, size: 32),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text('J\'importe ma sauvegarde\nde « Gestion budget » (.mmbackup)',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              GlassCard(
                onTap: () async {
                  if (!await pickAndRestore(context, ref)) return;
                  if (context.mounted) context.go('/');
                },
                child: Row(children: [
                  Icon(Icons.restore_rounded, color: s.accent, size: 32),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text('Je restaure ma sauvegarde\nde Budget (.budgetbackup)',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              GlassCard(
                onTap: () async {
                  await seedTemplates(db);
                  await seedDefaultAccount(db, await ref.read(repoProvider).mainCurrency());
                  await db.putSetting('onboarded', '1');
                  if (context.mounted) context.go('/');
                },
                child: Row(children: [
                  Icon(Icons.auto_awesome_rounded, color: s.accent, size: 32),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text('Je commence de zéro\navec des catégories prêtes à l\'emploi',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
