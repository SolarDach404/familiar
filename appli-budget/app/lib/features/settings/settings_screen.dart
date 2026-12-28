import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/notifications.dart';
import '../../data/connection/connection.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';
import '../../widgets/common.dart';
import '../currencies/online_rates.dart';
import '../security/lock.dart';
import '../sync/second_brain.dart';

/// Onglet « Plus » : accès à toutes les fonctions et aux réglages.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.bs;
    final db = ref.read(databaseProvider);
    String? get(String k) => ref.watch(settingProvider(k)).value;
    final hasPin = (get('pinHash') ?? '').isNotEmpty;
    final bio = get('biometric') == '1';
    final delay = int.tryParse(get('lockDelay') ?? '') ?? 0;
    final secure = get('secureScreen') != '0';
    final msd = int.tryParse(get('monthStartDay') ?? '') ?? 1;
    final remOn = get('dailyReminderOn') == '1';
    final remTime = get('dailyReminder') ?? '20:00';
    final accs = [for (final b in ref.watch(accountsProvider).value ?? []) b.account];
    // Même choix que le widget : réglage, sinon favori, sinon premier compte.
    final wantedAcc = int.tryParse(get('widgetAccountId') ?? '');
    final widgetAcc = (accs.where((a) => a.id == wantedAcc).firstOrNull ??
            accs.where((a) => a.favorite).firstOrNull ??
            accs.firstOrNull)
        ?.id;

    Widget nav(IconData i, String title, String route, {String? sub}) => ListTile(
          leading: Icon(i, color: s.accent),
          title: Text(title),
          subtitle: sub == null ? null : Text(sub),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push(route),
        );

    return AppPage(
      title: 'Plus',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          const SectionLabel('Mon argent'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              nav(Icons.account_balance_wallet_rounded, 'Comptes', '/accounts'),
              nav(Icons.category_rounded, 'Catégories', '/categories'),
              nav(Icons.savings_rounded, 'Budgets', '/budgets'),
              nav(Icons.autorenew_rounded, 'Récurrences et prévues', '/recurring'),
              nav(Icons.swap_horiz_rounded, 'Virement', '/transfer'),
              nav(Icons.currency_exchange_rounded, 'Devises et taux', '/currencies'),
            ]),
          ),
          const SectionLabel('Apparence'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              nav(Icons.palette_rounded, 'Style', '/settings/theme', sub: 'Inspiré de Briefing : styles, accents, Perso'),
              nav(Icons.widgets_rounded, 'Galerie du thème', '/settings/gallery'),
            ]),
          ),
          const SectionLabel('Données'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              nav(Icons.download_rounded, 'Importer mon ancienne appli (.mmbackup)', '/import'),
              nav(Icons.table_view_rounded, 'Importer un CSV / Excel', '/import-csv'),
              nav(Icons.backup_rounded, 'Sauvegardes', '/backup'),
              if (onlineFlavor)
                nav(Icons.cloud_sync_rounded, 'Second cerveau', '/sync',
                    sub: get(syncCodeKey) == null ? 'Relier l\'appli à ton site' : 'Appli reliée'),
            ]),
          ),
          const SectionLabel('Mois personnalisé'),
          GlassCard(
            child: Row(children: [
              const Expanded(child: Text('Le mois commence le')),
              DropdownButton<int>(
                value: msd,
                items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('$d'))],
                onChanged: (v) => db.putSetting('monthStartDay', '${v ?? 1}'),
              ),
            ]),
          ),
          const SectionLabel('Widget d\'écran d\'accueil'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: Icon(Icons.widgets_rounded, color: s.accent),
                title: const Text('Compte affiché'),
                subtitle: const Text('Ajoute le widget « Solde du compte » depuis l\'écran d\'accueil du téléphone (appui long).'),
                trailing: DropdownButton<int>(
                  value: widgetAcc,
                  items: [
                    for (final a in accs) DropdownMenuItem(value: a.id, child: Text(a.name)),
                  ],
                  onChanged: (v) => v == null ? null : db.putSetting('widgetAccountId', '$v'),
                ),
              ),
            ]),
          ),
          const SectionLabel('Sécurité'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              SwitchListTile(
                secondary: Icon(Icons.lock_rounded, color: s.accent),
                value: hasPin,
                title: const Text('Verrouiller avec un code'),
                subtitle: Text(hasPin ? 'Activé' : 'Désactivé : l\'appli s\'ouvre sans code'),
                onChanged: (v) async {
                  if (v) {
                    final pin = await _askNewPin(context);
                    if (pin == null) return;
                    await setPin(db, pin);
                    if (context.mounted) toast(context, 'Code activé');
                  } else {
                    if (!await confirm(context, 'Retirer le code ?', "L'appli ne sera plus verrouillée.", ok: 'Retirer', danger: true)) return;
                    await setPin(db, null);
                  }
                  await ref.read(lockProvider.notifier).refreshSettings();
                },
              ),
              if (hasPin) ...[
                ListTile(
                  leading: Icon(Icons.pin_rounded, color: s.accent),
                  title: const Text('Changer le code'),
                  onTap: () async {
                    final pin = await _askNewPin(context);
                    if (pin == null) return;
                    await setPin(db, pin);
                    await ref.read(lockProvider.notifier).refreshSettings();
                    if (context.mounted) toast(context, 'Code enregistré');
                  },
                ),
                SwitchListTile(
                  secondary: Icon(Icons.fingerprint_rounded, color: s.accent),
                  value: bio,
                  title: const Text('Déverrouiller aussi avec l\'empreinte'),
                  subtitle: const Text('Le code reste possible en secours.'),
                  onChanged: kIsWeb
                      ? null
                      : (v) async {
                          if (v && !await _confirmBiometric(context)) return;
                          await db.putSetting('biometric', v ? '1' : '0');
                        },
                ),
                ListTile(
                  title: const Text('Verrouiller après'),
                  trailing: DropdownButton<int>(
                    value: delay,
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('immédiatement')),
                      DropdownMenuItem(value: 30, child: Text('30 s')),
                      DropdownMenuItem(value: 60, child: Text('1 min')),
                      DropdownMenuItem(value: 300, child: Text('5 min')),
                      DropdownMenuItem(value: 900, child: Text('15 min')),
                    ],
                    onChanged: (v) async {
                      await db.putSetting('lockDelay', '${v ?? 0}');
                      await ref.read(lockProvider.notifier).refreshSettings();
                    },
                  ),
                ),
              ],
              SwitchListTile(
                value: secure,
                title: const Text('Masquer l\'aperçu dans les applis récentes'),
                subtitle: const Text('Empêche aussi les captures d\'écran.'),
                onChanged: (v) async {
                  await db.putSetting('secureScreen', v ? '1' : '0');
                  await applySecureScreen(v);
                },
              ),
            ]),
          ),
          const SectionLabel('Rappel quotidien'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              SwitchListTile(
                value: remOn,
                title: const Text('« Pense à noter tes dépenses »'),
                onChanged: (v) async {
                  if (v) await LocalNotifier.instance.requestPermission();
                  await db.putSetting('dailyReminderOn', v ? '1' : '0');
                  await _reschedule(db, v, remTime);
                },
              ),
              ListTile(
                title: const Text('Heure'),
                trailing: Text(remTime),
                onTap: () async {
                  final p = remTime.split(':');
                  final t = await showTimePicker(
                      context: context, initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])));
                  if (t == null) return;
                  final v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                  await db.putSetting('dailyReminder', v);
                  await _reschedule(db, remOn, v);
                },
              ),
            ]),
          ),
          const SectionLabel('Confidentialité'),
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Line(Icons.block_rounded, 'Aucune publicité, aucun pistage, aucun compte.'),
              _Line(Icons.phone_android_rounded, get(syncCodeKey) == null ? 'Tes données restent sur ce téléphone.' : 'Tes données vont seulement vers ton second cerveau.'),
              _Line(databaseIsEncrypted ? Icons.lock_rounded : Icons.lock_open_rounded,
                  databaseIsEncrypted ? 'Base de données chiffrée (clé dans le Keystore).' : 'Démo web : base en mémoire, non gardée.'),
              _Line(onlineFlavor ? Icons.cloud_rounded : Icons.cloud_off_rounded,
                  onlineFlavor ? 'Version online : Internet seulement pour les taux de change et ton second cerveau.' : 'Version hors ligne : aucun accès Internet.'),
            ]),
          ),
        ],
      ),
    );
  }

  Future<void> _reschedule(dynamic db, bool on, String time) async {
    final p = time.split(':');
    await LocalNotifier.instance.scheduleDaily(enabled: on, hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  /// Vérifie qu'une empreinte est enregistrée et la fait poser une fois.
  Future<bool> _confirmBiometric(BuildContext context) async {
    final auth = LocalAuthentication();
    try {
      final enrolled = await auth.canCheckBiometrics &&
          (await auth.getAvailableBiometrics()).isNotEmpty;
      if (!enrolled) {
        if (context.mounted) {
          toast(context, 'Aucune empreinte enregistrée : ajoute-la dans les réglages du téléphone');
        }
        return false;
      }
      final ok = await auth.authenticate(
        localizedReason: 'Pose ton doigt pour activer l\'empreinte',
        biometricOnly: true,
      );
      if (!ok && context.mounted) toast(context, 'Empreinte non reconnue');
      return ok;
    } catch (_) {
      if (context.mounted) toast(context, 'Empreinte indisponible sur ce téléphone');
      return false;
    }
  }

  Future<String?> _askNewPin(BuildContext context) async {
    final a = TextEditingController(), b = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Nouveau code PIN'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: '4 à 8 chiffres')),
          TextField(controller: b, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'Confirmer')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(c, a.text == b.text ? a.text : '!'), child: const Text('OK')),
        ],
      ),
    );
    if (r == null) return null;
    if (r == '!' || !RegExp(r'^\d{4,8}$').hasMatch(r)) {
      if (context.mounted) toast(context, 'Codes différents ou invalides (4 à 8 chiffres)');
      return null;
    }
    return r;
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, size: 18, color: context.bs.ok),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );
}
