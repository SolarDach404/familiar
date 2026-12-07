/// Chiffrement des sauvegardes `.budgetbackup` protégées par mot de passe.
///
/// Schéma : clé AES-256 dérivée du mot de passe par PBKDF2-HMAC-SHA256
/// (600 000 itérations par défaut, sel aléatoire de 16 octets), puis
/// AES-256-GCM (nonce aléatoire de 12 octets, MAC de 16 octets).
///
/// Choix PBKDF2 plutôt qu'Argon2id : le paquet `cryptography` n'a qu'une
/// implémentation Argon2id en Dart pur, très lente sur téléphone (plusieurs
/// dizaines de secondes avec des paramètres mémoire raisonnables) et gourmande
/// en mémoire. PBKDF2-HMAC-SHA256 avec 600 000 itérations correspond à la
/// recommandation OWASP 2023 et reste utilisable sur mobile.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Nombre d'itérations PBKDF2 par défaut (recommandation OWASP 2023).
const int defaultKdfIterations = 600000;

const int _saltLength = 16;
const int _nonceLength = 12;
const int _macLength = 16;

/// Paramètres de dérivation de clé, stockés dans `manifest.json` (`kdf`).
class KdfParams {
  const KdfParams({required this.salt, required this.iterations, required this.nonce});

  final Uint8List salt;
  final int iterations;
  final Uint8List nonce;

  Map<String, Object> toJson() => {
        'algorithm': 'PBKDF2-HMAC-SHA256',
        'cipher': 'AES-256-GCM',
        'iterations': iterations,
        'salt': base64.encode(salt),
        'nonce': base64.encode(nonce),
      };

  /// Lit les paramètres du manifeste. Lève [FormatException] s'ils sont invalides.
  factory KdfParams.fromJson(Map<String, dynamic> json) {
    final salt = json['salt'];
    final nonce = json['nonce'];
    final iterations = json['iterations'];
    if (salt is! String || nonce is! String || iterations is! int || iterations < 1) {
      throw const FormatException('Paramètres de chiffrement invalides');
    }
    return KdfParams(
      salt: base64.decode(salt),
      iterations: iterations,
      nonce: base64.decode(nonce),
    );
  }
}

/// Données chiffrées : `nonce (12) + texte chiffré + MAC (16)`.
class EncryptedPayload {
  const EncryptedPayload(this.bytes, this.params);
  final Uint8List bytes;
  final KdfParams params;
}

/// Erreur de déchiffrement : mot de passe faux ou données altérées.
class WrongPasswordException implements Exception {
  const WrongPasswordException();
  @override
  String toString() => 'Mot de passe incorrect ou sauvegarde altérée.';
}

Uint8List _randomBytes(int n) {
  final r = Random.secure();
  return Uint8List.fromList(List<int>.generate(n, (_) => r.nextInt(256)));
}

Future<SecretKey> _deriveKey(String password, Uint8List salt, int iterations) {
  final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);
  return kdf.deriveKeyFromPassword(password: password, nonce: salt);
}

/// Chiffre [plain] avec une clé dérivée de [password].
Future<EncryptedPayload> encryptWithPassword(
  Uint8List plain,
  String password, {
  int iterations = defaultKdfIterations,
}) async {
  final salt = _randomBytes(_saltLength);
  final nonce = _randomBytes(_nonceLength);
  final key = await _deriveKey(password, salt, iterations);
  final box = await AesGcm.with256bits().encrypt(plain, secretKey: key, nonce: nonce);
  return EncryptedPayload(
    box.concatenation(),
    KdfParams(salt: salt, iterations: iterations, nonce: nonce),
  );
}

/// Déchiffre [bytes] (`nonce + texte chiffré + MAC`).
///
/// Lève [WrongPasswordException] si le mot de passe est faux ou si les
/// données ont été modifiées (MAC invalide).
Future<Uint8List> decryptWithPassword(Uint8List bytes, String password, KdfParams params) async {
  if (bytes.length < _nonceLength + _macLength) throw const WrongPasswordException();
  final box = SecretBox.fromConcatenation(bytes, nonceLength: _nonceLength, macLength: _macLength);
  // Le nonce du manifeste doit être celui du fichier chiffré.
  if (!_sameBytes(box.nonce, params.nonce)) throw const WrongPasswordException();
  final key = await _deriveKey(password, params.salt, params.iterations);
  try {
    final plain = await AesGcm.with256bits().decrypt(box, secretKey: key);
    return Uint8List.fromList(plain);
  } on SecretBoxAuthenticationError {
    throw const WrongPasswordException();
  }
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
