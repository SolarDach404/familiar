import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/kv_store.dart';
import '../../data/providers.dart';
import '../../theme/familiar_theme.dart';
import 'pin.dart';

const _secure = MethodChannel('budget/secure');

/// Fonction de premier niveau pour `compute` (vérification dans un autre isolate).
Future<bool> _verifyPinArgs((String, String) a) => verifyPin(a.$1, a.$2);

/// Masque l'aperçu dans les applis récentes et bloque les captures (FLAG_SECURE).
Future<void> applyFlagSecure(bool on) async {
  if (kIsWeb) return;
  try {
    await _secure.invokeMethod('setSecure', on);
  } on MissingPluginException {
    // Tests ou plateforme sans support : rien à faire.
  }
}

/// Verrou au lancement et au retour dans l'appli (PIN et/ou empreinte, délai réglable).
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate> with WidgetsBindingObserver {
  late bool _locked = ref.read(keyValueStoreProvider).get('security.pin') != null &&
      ref.read(appSettingsProvider)['security.lockEnabled'] == '1';
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    applyFlagSecure(ref.read(appSettingsProvider)['security.flagSecure'] != '0');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = ref.read(appSettingsProvider);
    final enabled = s['security.lockEnabled'] == '1' && ref.read(keyValueStoreProvider).get('security.pin') != null;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final delay = int.tryParse(s['security.lockDelaySec'] ?? '') ?? 0;
      if (shouldLock(enabled: enabled, leftAt: _leftAt, now: DateTime.now(), delaySec: delay) && _leftAt != null) {
        setState(() => _locked = true);
      }
      _leftAt = null;
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (_locked) Positioned.fill(child: LockScreen(onUnlocked: () => setState(() => _locked = false))),
      ]);
}

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;
  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    if (ref.read(appSettingsProvider)['security.biometric'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bio());
    }
  }

  Future<void> _bio() async {
    try {
      final ok = await LocalAuthentication().authenticate(localizedReason: 'Déverrouiller Mon budget', biometricOnly: true);
      if (ok) widget.onUnlocked();
    } catch (_) {
      // Empreinte indisponible : le PIN reste possible.
    }
  }

  KeyValueStore get _kv => ref.read(keyValueStoreProvider);
  int get _fails => int.tryParse(_kv.get('security.fails') ?? '') ?? 0;
  DateTime? get _blockedUntil => DateTime.tryParse(_kv.get('security.blockedUntil') ?? '');

  /// Les chiffres tapés ne sont jamais perdus, même pendant une vérification.
  void _digit(String d) {
    setState(() {
      _error = null;
      if (d == '⌫') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_pin.length < 8) {
        _pin = '$_pin$d';
      }
    });
  }

  /// Vérifie le code (hors du fil de l'interface : PBKDF2 est lent).
  Future<void> _submit() async {
    if (_checking || _pin.length < 4) return;
    final until = _blockedUntil;
    if (until != null && DateTime.now().isBefore(until)) {
      final s = until.difference(DateTime.now()).inSeconds + 1;
      setState(() => _error = 'Trop d\'essais : réessaie dans $s s');
      return;
    }
    final stored = _kv.get('security.pin');
    if (stored == null) return widget.onUnlocked();
    final pin = _pin;
    setState(() => _checking = true);
    final ok = await compute(_verifyPinArgs, (pin, stored));
    if (!mounted) return;
    if (ok) {
      await _kv.set('security.fails', null);
      await _kv.set('security.blockedUntil', null);
      widget.onUnlocked();
      return;
    }
    final fails = _fails + 1;
    await _kv.set('security.fails', '$fails');
    final wait = lockoutAfter(fails);
    if (wait > Duration.zero) await _kv.set('security.blockedUntil', DateTime.now().add(wait).toIso8601String());
    setState(() {
      _checking = false;
      _pin = '';
      _error = wait > Duration.zero ? 'Code incorrect. Attends ${wait.inSeconds} s.' : 'Code incorrect';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ext = context.familiar;
    final bio = ref.watch(appSettingsProvider)['security.biometric'] == '1';
    return Material(
      color: ext.bg,
      child: SafeArea(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.lock_rounded, size: 48, color: t.colorScheme.primary),
          const SizedBox(height: 12),
          Text('Mon budget est verrouillé', style: t.textTheme.titleLarge),
          const SizedBox(height: 16),
          Semantics(
            label: '${_pin.length} chiffres saisis',
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < (_pin.length < 4 ? 4 : _pin.length); i++)
                Container(
                  margin: const EdgeInsets.all(6),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? t.colorScheme.primary : t.colorScheme.onSurface.withValues(alpha: .2),
                  ),
                ),
            ]),
          ),
          SizedBox(height: 24, child: Text(_error ?? '', style: TextStyle(color: t.colorScheme.error))),
          if (bio)
            IconButton(tooltip: 'Empreinte', onPressed: _bio, icon: const Icon(Icons.fingerprint_rounded, size: 36)),
          for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['⌫', '0', 'ok']])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final k in row)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: k == 'ok'
                        ? IconButton.filled(
                            tooltip: 'Valider',
                            onPressed: _checking || _pin.length < 4 ? null : _submit,
                            icon: _checking
                                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.check_rounded, size: 32),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(shape: const CircleBorder()),
                            onPressed: () => _digit(k),
                            child: Text(k, semanticsLabel: k == '⌫' ? 'Effacer' : k, style: const TextStyle(fontSize: 26)),
                          ),
                  ),
                ),
            ]),
        ]),
      ),
    );
  }
}
