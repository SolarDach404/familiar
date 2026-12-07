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
  bool _busy = false;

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

  Future<void> _digit(String d) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _pin = d == '⌫' ? (_pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1)) : '$_pin$d';
    });
    final stored = ref.read(keyValueStoreProvider).get('security.pin');
    if (stored == null || _pin.length < 4) return;
    _busy = true;
    final ok = await verifyPin(_pin, stored);
    _busy = false;
    if (ok) {
      widget.onUnlocked();
    } else if (_pin.length >= 8) {
      setState(() {
        _pin = '';
        _error = 'Code incorrect';
      });
    }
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
          for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['bio', '0', '⌫']])
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final k in row)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: k == 'bio'
                        ? (bio
                            ? IconButton(tooltip: 'Empreinte', onPressed: _bio, icon: const Icon(Icons.fingerprint_rounded, size: 32))
                            : const SizedBox.shrink())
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
