import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/kv_store.dart';
import '../../data/providers.dart';
import '../common/widgets.dart';
import 'lock.dart';
import 'pin.dart';

/// Réglages de sécurité : code PIN, empreinte, délai, aperçu masqué.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appSettingsProvider);
    final set = ref.read(appSettingsProvider.notifier).set;
    final hasPin = ref.watch(keyValueStoreProvider).get('security.pin') != null;
    final delay = int.tryParse(s['security.lockDelaySec'] ?? '') ?? 0;
    const delays = {0: 'Immédiatement', 30: '30 secondes', 60: '1 minute', 300: '5 minutes', 900: '15 minutes'};
    return Scaffold(
      appBar: AppBar(title: const Text('Sécurité')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.pin_rounded),
          title: Text(hasPin ? 'Changer le code PIN' : 'Créer un code PIN'),
          subtitle: const Text('4 à 8 chiffres'),
          onTap: () => _setPin(context, ref),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.lock_rounded),
          title: const Text('Verrouiller l\'appli'),
          subtitle: Text(hasPin ? 'Au lancement et au retour dans l\'appli' : 'Crée d\'abord un code PIN'),
          value: hasPin && s['security.lockEnabled'] == '1',
          onChanged: hasPin ? (v) => set('security.lockEnabled', v ? '1' : '0') : null,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.fingerprint_rounded),
          title: const Text('Déverrouiller avec l\'empreinte'),
          value: s['security.biometric'] == '1',
          onChanged: !hasPin
              ? null
              : (v) async {
                  if (v) {
                    final auth = LocalAuthentication();
                    final ok = await auth.isDeviceSupported() &&
                        await auth.authenticate(localizedReason: 'Activer l\'empreinte', biometricOnly: true);
                    if (!ok) {
                      if (context.mounted) toast(context, 'Empreinte indisponible sur cet appareil');
                      return;
                    }
                  }
                  await set('security.biometric', v ? '1' : '0');
                },
        ),
        ListTile(
          leading: const Icon(Icons.timer_rounded),
          title: const Text('Délai avant verrouillage'),
          trailing: DropdownButton<int>(
            value: delays.containsKey(delay) ? delay : 0,
            items: [for (final e in delays.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => set('security.lockDelaySec', '${v ?? 0}'),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.visibility_off_rounded),
          title: const Text('Masquer l\'aperçu (applis récentes)'),
          subtitle: const Text('Bloque aussi les captures d\'écran'),
          value: s['security.flagSecure'] != '0',
          onChanged: (v) async {
            await set('security.flagSecure', v ? '1' : '0');
            await applyFlagSecure(v);
          },
        ),
        if (hasPin)
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded),
            title: const Text('Supprimer le code PIN'),
            onTap: () async {
              if (await confirm(context, 'Supprimer le code ?', 'L\'appli ne sera plus verrouillée.', ok: 'Supprimer')) {
                await ref.read(keyValueStoreProvider).set('security.pin', null);
                await set('security.lockEnabled', '0');
                await set('security.biometric', '0');
              }
            },
          ),
      ]),
    );
  }

  Future<void> _setPin(BuildContext context, WidgetRef ref) async {
    final a = TextEditingController(), b = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Code PIN'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, keyboardType: TextInputType.number, maxLength: 8,
              decoration: const InputDecoration(labelText: 'Nouveau code')),
          TextField(controller: b, obscureText: true, keyboardType: TextInputType.number, maxLength: 8,
              decoration: const InputDecoration(labelText: 'Confirmer')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true) return;
    if (!validPin(a.text) || a.text != b.text) {
      if (context.mounted) toast(context, 'Codes différents ou invalides (4 à 8 chiffres)');
      return;
    }
    await ref.read(keyValueStoreProvider).set('security.pin', await hashPin(a.text));
    await ref.read(appSettingsProvider.notifier).set('security.lockEnabled', '1');
    if (context.mounted) toast(context, 'Code enregistré, verrouillage activé');
  }
}
