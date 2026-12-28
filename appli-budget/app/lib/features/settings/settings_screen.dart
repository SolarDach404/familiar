import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/connection/connection.dart' show isDemo;
import '../../data/providers.dart';
import '../../theme/widgets/glass_card.dart';
import '../common/widgets.dart';
import '../currencies/online_rates.dart';
import '../recurring/notifications.dart';

/// Onglet « Plus » : tous les réglages et les écrans secondaires.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appSettingsProvider);
    final n = ref.read(appSettingsProvider.notifier);
    final startDay = int.tryParse(s['monthStartDay'] ?? '') ?? 1;
    final reminderOn = s['reminder.daily.enabled'] == '1';
    final reminderTime = s['reminder.daily.time'] ?? '20:00';
    final t = Theme.of(context);

    Widget link(IconData icon, String title, String route, {String? subtitle}) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(route),
        );

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
      const SectionTitle('Mon argent'),
      GlassCard(
        padding: const EdgeInsets.all(4),
        child: Column(children: [
          link(Icons.account_balance_wallet_rounded, 'Comptes', '/accounts'),
          link(Icons.category_rounded, 'Catégories', '/categories'),
          link(Icons.savings_rounded, 'Budgets', '/budgets', subtitle: 'Alerte à 80 % puis 100 %'),
          link(Icons.repeat_rounded, 'Paiements récurrents', '/recurring'),
          link(Icons.trending_up_rounded, 'Prévision du solde', '/forecast'),
          link(Icons.currency_exchange_rounded, 'Devises et taux', '/currencies'),
          link(Icons.search_rounded, 'Rechercher', '/search'),
        ]),
      ),
      const SectionTitle('Apparence'),
      GlassCard(
        padding: const EdgeInsets.all(4),
        child: Column(children: [
          link(Icons.palette_rounded, 'Galerie de thèmes', '/settings/gallery'),
          link(Icons.tune_rounded, 'Éditeur de style', '/settings/style', subtitle: 'Couleurs, fond, codes FD-'),
        ]),
      ),
      const SectionTitle('Réglages'),
      GlassCard(
        padding: const EdgeInsets.all(4),
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.event_repeat_rounded),
            title: const Text('Début du mois'),
            subtitle: Text(startDay == 1 ? 'Le 1er (mois calendaire)' : 'Le $startDay (ex. jour de paie)'),
            trailing: DropdownButton<int>(
              value: startDay,
              underline: const SizedBox(),
              items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d'))],
              onChanged: (v) {
                if (v == null) return;
                n.set('monthStartDay', '$v');
                ref.read(periodProvider.notifier).reset();
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_active_rounded),
            title: const Text('Rappel quotidien'),
            subtitle: Text('Pense à noter tes dépenses, à $reminderTime'),
            value: reminderOn,
            onChanged: isDemo
                ? null
                : (v) async {
                    if (v && !await Notifications.instance.requestPermission()) {
                      if (context.mounted) toast(context, 'Notifications refusées dans les réglages du téléphone');
                      return;
                    }
                    await n.set('reminder.daily.enabled', v ? '1' : '0');
                    v
                        ? await Notifications.instance.scheduleDaily(reminderTime)
                        : await Notifications.instance.cancel(Notifications.dailyId);
                  },
          ),
          if (reminderOn)
            ListTile(
              leading: const SizedBox(width: 24),
              title: const Text('Heure du rappel'),
              trailing: Text(reminderTime, style: t.textTheme.titleMedium),
              onTap: () async {
                final p = reminderTime.split(':');
                final tod = await showTimePicker(
                    context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
                if (tod == null) return;
                final hhmm = '${tod.hour.toString().padLeft(2, '0')}:${tod.minute.toString().padLeft(2, '0')}';
                await n.set('reminder.daily.time', hhmm);
                await Notifications.instance.scheduleDaily(hhmm);
              },
            ),
          link(Icons.lock_rounded, 'Verrouillage et confidentialité', '/settings/security', subtitle: 'Code, empreinte, captures d\'écran'),
        ]),
      ),
      const SectionTitle('Données'),
      GlassCard(
        padding: const EdgeInsets.all(4),
        child: Column(children: [
          if (onlineFlavor) link(Icons.sync_rounded, 'Relier au second cerveau', '/sync', subtitle: 'Envoi automatique vers ton site'),
          link(Icons.backup_rounded, 'Sauvegardes et export', '/backup'),
          link(Icons.move_to_inbox_rounded, 'Importer mon ancienne appli (.mmbackup)', '/import/mmbackup'),
          link(Icons.table_view_rounded, 'Importer un fichier CSV', '/import/csv'),
        ]),
      ),
      const SectionTitle('Vie privée'),
      GlassCard(
        child: Text(
          onlineFlavor
              ? 'Version « en ligne » : Internet sert seulement à deux choses, éteintes tant que tu ne les actives pas. '
                  'Les taux de change de la BCE (seuls des codes de devises partent) et l\'envoi vers ton second cerveau '
                  '(tes comptes et opérations, vers ton site uniquement). '
                  'Aucune publicité, aucun traceur, aucun compte. Base chiffrée sur le téléphone.'
              : 'Version « hors ligne » : l\'appli n\'a pas la permission Internet. '
                  'Rien ne sort de ton téléphone. Aucune publicité, aucun traceur, aucun compte. '
                  'Base chiffrée, clé gardée par le téléphone.',
        ),
      ),
      if (isDemo)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('Mode démo (navigateur) : les données disparaissent en fermant la page.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ),
    ]);
  }
}
