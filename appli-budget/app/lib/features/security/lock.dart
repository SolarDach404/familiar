import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../data/db.dart';
import '../../providers.dart';
import '../../theme/briefing_theme.dart';
import '../../theme/widgets.dart';

/// Empreinte d'un code PIN : SHA-256 itéré 20 000 fois avec un sel aléatoire.
String hashPin(String pin, String salt) {
  List<int> h = utf8.encode('$salt:$pin');
  for (var i = 0; i < 20000; i++) {
    h = sha256.convert(h).bytes;
  }
  return base64Encode(h);
}

String newSalt() {
  final r = Random.secure();
  return base64Encode(List.generate(16, (_) => r.nextInt(256)));
}

Future<void> setPin(AppDatabase db, String? pin) async {
  if (pin == null) {
    await db.putSetting('pinHash', '');
    await db.putSetting('biometric', '0');
    return;
  }
  final salt = newSalt();
  await db.putSetting('pinSalt', salt);
  await db.putSetting('pinHash', hashPin(pin, salt));
  await db.putSetting('pinLength', '${pin.length}');
}

Future<bool> checkPin(AppDatabase db, String pin) async {
  final salt = await db.getSetting('pinSalt') ?? '';
  final h = await db.getSetting('pinHash') ?? '';
  return h.isNotEmpty && hashPin(pin, salt) == h;
}

/// Masque l'aperçu dans les applis récentes (FLAG_SECURE, Android).
Future<void> applySecureScreen(bool on) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await const MethodChannel('budget/secure').invokeMethod('setSecure', on);
  } on MissingPluginException {
    // Tests et web.
  }
}

/// Verrouillé ou non. Se verrouille au lancement et au retour dans l'appli
/// après le délai réglé (`lockDelay`, en secondes).
class LockController extends Notifier<bool> {
  DateTime? _pausedAt;
  bool _enabled = false;
  int _delay = 0;

  @override
  bool build() => false;

  Future<void> init() async {
    final db = ref.read(databaseProvider);
    _enabled = (await db.getSetting('pinHash') ?? '').isNotEmpty;
    _delay = int.tryParse(await db.getSetting('lockDelay') ?? '') ?? 0;
    state = _enabled;
  }

  Future<void> refreshSettings() async {
    final db = ref.read(databaseProvider);
    _enabled = (await db.getSetting('pinHash') ?? '').isNotEmpty;
    _delay = int.tryParse(await db.getSetting('lockDelay') ?? '') ?? 0;
  }

  void paused() => _pausedAt = DateTime.now();

  void resumed() {
    if (!_enabled || _pausedAt == null) return;
    if (DateTime.now().difference(_pausedAt!).inSeconds >= _delay) state = true;
    _pausedAt = null;
  }

  void unlock() => state = false;
}

final lockProvider = NotifierProvider<LockController, bool>(LockController.new);

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});
  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String pin = '';
  String? error;
  bool bio = false;

  /// Longueur du code (inconnue pour un code créé avant la 1.3).
  int? pinLength;

  @override
  void initState() {
    super.initState();
    _tryBio();
    ref.read(databaseProvider).getSetting('pinLength').then((v) => pinLength = int.tryParse(v ?? ''));
  }

  Future<void> _tryBio() async {
    final on = await ref.read(databaseProvider).getSetting('biometric') == '1';
    if (!on || kIsWeb || !mounted) return;
    setState(() => bio = true);
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'Déverrouille ton budget',
        biometricOnly: true,
      );
      if (ok) ref.read(lockProvider.notifier).unlock();
    } catch (_) {}
  }

  Future<void> _key(String k) async {
    HapticFeedback.selectionClick();
    setState(() {
      error = null;
      if (k == '⌫') {
        if (pin.isNotEmpty) pin = pin.substring(0, pin.length - 1);
      } else if (pin.length < 8) {
        pin += k;
      }
    });
    final typed = pin;
    if (typed.length >= 4 && await checkPin(ref.read(databaseProvider), typed)) {
      ref.read(lockProvider.notifier).unlock();
    } else if (mounted && typed == pin && typed.length == (pinLength ?? 8)) {
      setState(() {
        error = 'Code incorrect';
        pin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return AuroraBackground(
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.lock_rounded, size: 40, color: s.accent),
                const SizedBox(height: 12),
                GlowText('Budget verrouillé', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 20),
                Semantics(
                  label: '${pin.length} chiffres saisis',
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < (pin.length < 4 ? 4 : pin.length); i++)
                      Container(
                        margin: const EdgeInsets.all(6),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < pin.length ? s.accent : Colors.transparent,
                          border: Border.all(color: s.mute),
                        ),
                      ),
                  ]),
                ),
                SizedBox(height: 24, child: error == null ? null : Text(error!, style: TextStyle(color: s.danger))),
                for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['bio', '0', '⌫']])
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final k in row)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: k == 'bio'
                            ? SizedBox(
                                width: 68,
                                height: 68,
                                child: bio
                                    ? IconButton(onPressed: _tryBio, icon: const Icon(Icons.fingerprint_rounded, size: 32), tooltip: 'Empreinte')
                                    : null,
                              )
                            : SizedBox(
                                width: 68,
                                height: 68,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(shape: const CircleBorder(), padding: EdgeInsets.zero),
                                  onPressed: () => _key(k),
                                  child: Text(k, style: const TextStyle(fontSize: 24), semanticsLabel: k == '⌫' ? 'Effacer' : k),
                                ),
                              ),
                      ),
                  ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
