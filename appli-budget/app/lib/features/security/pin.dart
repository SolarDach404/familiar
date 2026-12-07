import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Code PIN stocké uniquement sous forme d'empreinte PBKDF2-SHA256 salée (`security.pin`,
/// jamais exporté dans les sauvegardes). Format : `pbkdf2$<itérations>$<sel b64>$<hash b64>`.
Future<String> hashPin(String pin, {int iterations = 120000, List<int>? salt}) async {
  final s = salt ?? List<int>.generate(16, (_) => Random.secure().nextInt(256));
  final key = await Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256)
      .deriveKeyFromPassword(password: pin, nonce: s);
  final h = await key.extractBytes();
  return 'pbkdf2\$$iterations\$${base64Encode(s)}\$${base64Encode(h)}';
}

Future<bool> verifyPin(String pin, String stored) async {
  final p = stored.split(r'$');
  if (p.length != 4 || p[0] != 'pbkdf2') return false;
  final again = await hashPin(pin, iterations: int.parse(p[1]), salt: base64Decode(p[2]));
  // Comparaison à temps constant.
  final a = utf8.encode(again), b = utf8.encode(stored);
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

bool validPin(String pin) => RegExp(r'^\d{4,8}$').hasMatch(pin);

/// Faut-il verrouiller au retour dans l'appli ?
bool shouldLock({required bool enabled, required DateTime? leftAt, required DateTime now, required int delaySec}) {
  if (!enabled) return false;
  if (leftAt == null) return true;
  return now.difference(leftAt).inSeconds >= delaySec;
}

/// Attente imposée après [failures] codes faux d'affilée : rien jusqu'à 4,
/// puis 30 s, 1 min, 2 min… plafonné à 1 h (freine les essais au hasard).
Duration lockoutAfter(int failures) {
  if (failures < 5) return Duration.zero;
  final secs = 30 * (1 << (failures - 5).clamp(0, 7));
  return Duration(seconds: secs > 3600 ? 3600 : secs);
}
