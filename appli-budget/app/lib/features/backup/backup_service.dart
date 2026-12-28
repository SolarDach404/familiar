import 'dart:convert';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';

import '../../data/db.dart';

/// Format `.budgetbackup` : ZIP contenant
/// - `manifest.json` : date, version de l'appli, SHA-256 des données ;
/// - `data.json` (sans mot de passe) ou `data.enc` (AES-256-GCM, clé dérivée
///   du mot de passe par PBKDF2-HMAC-SHA256, 600 000 itérations).
const backupSchemaVersion = 1;
const appVersion = '1.3.0';
const pbkdf2Iterations = 600000;

/// Réglages propres à ce téléphone : absents des sauvegardes, et gardés tels
/// quels par une restauration (le code PIN d'un autre téléphone ou l'ancienne
/// clé du site ne doivent pas revenir).
bool isDeviceSetting(String key) =>
    key.startsWith('security.') || const {'pinSalt', 'pinHash', 'pinLength', 'biometric'}.contains(key);

class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BackupPreview {
  BackupPreview(this.manifest, this.counts, this.data);
  final Map<String, Object?> manifest;
  final Map<String, int> counts;
  final Map<String, Object?> data;
  bool get encrypted => manifest['encrypted'] == true;
}

/// Toutes les tables, en JSON.
Future<Map<String, Object?>> exportData(AppDatabase db) async => {
      'schemaVersion': backupSchemaVersion,
      'dbSchemaVersion': db.schemaVersion,
      'accounts': [for (final r in await db.select(db.accounts).get()) r.toJson()],
      'categories': [for (final r in await db.select(db.categories).get()) r.toJson()],
      'transactions': [for (final r in await db.select(db.transactions).get()) r.toJson()],
      'transfers': [for (final r in await db.select(db.transfers).get()) r.toJson()],
      'recurring': [for (final r in await db.select(db.recurringRules).get()) r.toJson()],
      'rates': [for (final r in await db.select(db.rates).get()) r.toJson()],
      'settings': [
        for (final r in await db.select(db.settings).get())
          if (!isDeviceSetting(r.key)) r.toJson(),
      ],
    };

Future<Uint8List> buildBackup(AppDatabase db, {String? password, DateTime? now}) async {
  final data = utf8.encode(jsonEncode(await exportData(db)));
  final sha = hash.sha256.convert(data).toString();
  final manifest = <String, Object?>{
    'format': 'budgetbackup',
    'schemaVersion': backupSchemaVersion,
    'created': (now ?? DateTime.now()).toIso8601String(),
    'appVersion': appVersion,
    'sha256': sha,
    'encrypted': password != null && password.isNotEmpty,
  };
  final zip = Archive();
  if (password != null && password.isNotEmpty) {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final key = await _deriveKey(password, salt, pbkdf2Iterations);
    final box = await AesGcm.with256bits().encrypt(data, secretKey: key);
    manifest.addAll({
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': pbkdf2Iterations,
      'salt': base64Encode(salt),
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'cipher': 'AES-256-GCM',
    });
    zip.addFile(ArchiveFile.bytes('data.enc', box.cipherText));
  } else {
    zip.addFile(ArchiveFile.bytes('data.json', data));
  }
  zip.addFile(ArchiveFile.string('manifest.json', jsonEncode(manifest)));
  return ZipEncoder().encodeBytes(zip);
}

Future<SecretKey> _deriveKey(String password, List<int> salt, int iterations) =>
    Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256)
        .deriveKeyFromPassword(password: password, nonce: salt);

/// Lit une sauvegarde (sans rien modifier). [password] si chiffrée.
Future<BackupPreview> readBackupFile(Uint8List bytes, {String? password}) async {
  try {
    return await _readBackupFile(bytes, password);
  } on BackupException {
    rethrow;
  } catch (_) {
    // JSON illisible, champ absent ou d'un autre type.
    throw BackupException('Sauvegarde abîmée ou incomplète.');
  }
}

Future<BackupPreview> _readBackupFile(Uint8List bytes, String? password) async {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw BackupException("Ce fichier n'est pas une sauvegarde .budgetbackup.");
  }
  final mf = zip.findFile('manifest.json');
  if (mf == null) {
    throw BackupException(zip.findFile('MyFinance.db') == null
        ? "Ce fichier n'est pas une sauvegarde de Budget."
        : 'Cette sauvegarde vient de l\'ancienne appli : ouvre Plus, puis « Importer mon ancienne appli ».');
  }
  final manifest = (jsonDecode(utf8.decode(mf.content)) as Map).cast<String, Object?>();
  if (manifest['format'] != 'budgetbackup') throw BackupException('Format inconnu.');
  if (manifest.containsKey('formatVersion')) {
    throw BackupException('Cette sauvegarde vient de l\'appli « Mon budget », pas de celle-ci.');
  }
  Uint8List data;
  if (manifest['encrypted'] == true) {
    if (password == null || password.isEmpty) throw BackupException('Mot de passe requis.');
    final enc = zip.findFile('data.enc');
    if (enc == null) throw BackupException('data.enc manquant.');
    final key = await _deriveKey(password, base64Decode(manifest['salt'] as String),
        (manifest['iterations'] as num).toInt());
    try {
      data = Uint8List.fromList(await AesGcm.with256bits().decrypt(
        SecretBox(enc.content,
            nonce: base64Decode(manifest['nonce'] as String), mac: Mac(base64Decode(manifest['mac'] as String))),
        secretKey: key,
      ));
    } on SecretBoxAuthenticationError {
      throw BackupException('Mot de passe incorrect.');
    }
  } else {
    final f = zip.findFile('data.json');
    if (f == null) throw BackupException('data.json manquant.');
    data = f.content;
  }
  if (hash.sha256.convert(data).toString() != manifest['sha256']) {
    throw BackupException('Sauvegarde abîmée (empreinte SHA-256 différente).');
  }
  final json = (jsonDecode(utf8.decode(data)) as Map).cast<String, Object?>();
  if ((json['schemaVersion'] as num? ?? 0) > backupSchemaVersion) {
    throw BackupException("Sauvegarde faite avec une version plus récente de l'appli.");
  }
  return BackupPreview(manifest, {
    for (final k in ['accounts', 'categories', 'transactions', 'transfers', 'recurring'])
      k: (json[k] as List?)?.length ?? 0,
  }, json);
}

/// Remplace TOUT le contenu de la base par la sauvegarde, en une transaction.
Future<void> restoreData(AppDatabase db, Map<String, Object?> json) => db.transaction(() async {
      List<Map<String, dynamic>> rows(String k) =>
          [for (final r in (json[k] as List? ?? [])) (r as Map).cast<String, dynamic>()];
      await db.customStatement('PRAGMA defer_foreign_keys = ON');
      for (final TableInfo t in [db.transactions, db.transfers, db.recurringRules, db.categories, db.accounts, db.rates]) {
        await db.delete(t).go();
      }
      final settings = [for (final r in rows('settings')) Setting.fromJson(r)];
      for (final s in await db.select(db.settings).get()) {
        if (!isDeviceSetting(s.key)) await db.delete(db.settings).delete(s);
      }
      await db.batch((b) {
        b.insertAll(db.accounts, [for (final r in rows('accounts')) Account.fromJson(r)]);
        // Parents avant enfants (sous-catégories).
        final cats = [for (final r in rows('categories')) Category.fromJson(r)]
          ..sort((a, c) => (a.parentId == null ? 0 : 1).compareTo(c.parentId == null ? 0 : 1));
        b.insertAll(db.categories, cats);
        b.insertAll(db.recurringRules, [for (final r in rows('recurring')) RecurringRule.fromJson(r)]);
        b.insertAll(db.transactions, [for (final r in rows('transactions')) Txn.fromJson(r)]);
        b.insertAll(db.transfers, [for (final r in rows('transfers')) Transfer.fromJson(r)]);
        b.insertAll(db.rates, [for (final r in rows('rates')) Rate.fromJson(r)]);
        b.insertAll(db.settings, [for (final s in settings) if (!isDeviceSetting(s.key)) s]);
      });
    });
