/// Sauvegarde complète `.budgetbackup` : export, lecture (aperçu) et restauration.
///
/// Format : archive ZIP contenant
/// - `manifest.json` : `{"format":"budgetbackup","formatVersion":1,"createdAt":…,
///   "appVersion":"1.0.0","schemaVersion":2,"sha256":…,"encrypted":bool,"kdf":{…}}` ;
/// - `data.json` (ou `data.json.enc` si un mot de passe est donné) :
///   `{"schemaVersion":2,"tables":{"accounts":[…], …}}`.
///
/// Le `sha256` porte toujours sur les octets de `data.json` EN CLAIR.
/// Les réglages dont la clé commence par `security.` (code PIN…) ne sont
/// jamais sauvegardés, et ceux de l'appareil sont conservés à la restauration.
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../data/database.dart';
import 'backup_crypto.dart';

export 'backup_crypto.dart' show defaultKdfIterations;

const String backupExtension = '.budgetbackup';
const String backupFormat = 'budgetbackup';
const int backupFormatVersion = 1;
const String backupAppVersion = '1.0.0';

/// Dernière version de schéma que cette version de l'appli sait restaurer.
const int supportedSchemaVersion = 2;

/// Préfixe des réglages exclus des sauvegardes.
const String securitySettingsPrefix = 'security.';

const _manifestName = 'manifest.json';
const _dataName = 'data.json';
const _encName = 'data.json.enc';

/// Erreur lisible (en français) lors de la lecture d'une sauvegarde.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Ordre d'insertion (parents avant enfants pour les clés étrangères).
const List<String> backupTables = [
  'accounts',
  'categories',
  'recurring_rules',
  'transactions',
  'transfers',
  'budgets',
  'rates',
  'settings',
];

/// Les dates sont écrites en ISO-8601 (UTC). Les enums restent leur index entier
/// (c'est ce que font déjà les `toJson()` générés par drift).
class _IsoSerializer extends ValueSerializer {
  const _IsoSerializer();
  static const _defaults = ValueSerializer.defaults(serializeDateTimeValuesAsString: true);

  @override
  dynamic toJson<T>(T value) => value is DateTime ? value.toUtc().toIso8601String() : _defaults.toJson<T>(value);

  @override
  T fromJson<T>(dynamic json) => _defaults.fromJson<T>(json);
}

const _serializer = _IsoSerializer();

typedef _FromJson = Insertable<dynamic> Function(Map<String, dynamic> json, {ValueSerializer? serializer});

class _TableSpec {
  const _TableSpec(this.table, this.fromJson);
  final TableInfo<Table, dynamic> table;
  final _FromJson fromJson;
}

Map<String, _TableSpec> _specs(AppDatabase db) => {
      'accounts': _TableSpec(db.accounts, Account.fromJson),
      'categories': _TableSpec(db.categories, Category.fromJson),
      'recurring_rules': _TableSpec(db.recurringRules, RecurringRule.fromJson),
      'transactions': _TableSpec(db.transactions, Txn.fromJson),
      'transfers': _TableSpec(db.transfers, Transfer.fromJson),
      'budgets': _TableSpec(db.budgets, Budget.fromJson),
      'rates': _TableSpec(db.rates, RateRow.fromJson),
      'settings': _TableSpec(db.settings, Setting.fromJson),
    };

/// Horodatage `YYYYMMDD-HHMMSS` (heure locale) pour les noms de fichiers.
String backupTimestamp(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year.toString().padLeft(4, '0')}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';
}

/// Lit toutes les lignes de toutes les tables (réglages `security.*` exclus).
Future<Map<String, List<Map<String, dynamic>>>> _dumpTables(AppDatabase db) async {
  final specs = _specs(db);
  final out = <String, List<Map<String, dynamic>>>{};
  for (final name in backupTables) {
    final rows = await db.select(specs[name]!.table).get();
    out[name] = [
      for (final r in rows) (r as DataClass).toJson(serializer: _serializer),
    ];
  }
  out['settings']!.removeWhere((s) => (s['key'] as String).startsWith(securitySettingsPrefix));
  // Catégories : parents d'abord, pour une insertion sans conflit de clé étrangère.
  out['categories']!.sort((a, b) {
    final pa = a['parentId'] == null ? 0 : 1;
    final pb = b['parentId'] == null ? 0 : 1;
    return pa != pb ? pa - pb : (a['id'] as int).compareTo(b['id'] as int);
  });
  return out;
}

/// Crée une sauvegarde `.budgetbackup` (octets du ZIP).
///
/// [password] : si donné, `data.json` est remplacé par `data.json.enc` (AES-256-GCM).
/// [iterations] : itérations PBKDF2 (réduit uniquement dans les tests).
Future<Uint8List> exportBackup(
  AppDatabase db, {
  String? password,
  int iterations = defaultKdfIterations,
  DateTime? now,
}) async {
  final tables = await db.transaction(() => _dumpTables(db));
  final data = utf8.encode(jsonEncode({'schemaVersion': db.schemaVersion, 'tables': tables}));
  final sha = crypto.sha256.convert(data).toString();

  final archive = Archive();
  Map<String, Object>? kdf;
  if (password != null && password.isNotEmpty) {
    final enc = await encryptWithPassword(data, password, iterations: iterations);
    kdf = enc.params.toJson();
    archive.addFile(ArchiveFile.bytes(_encName, enc.bytes));
  } else {
    archive.addFile(ArchiveFile.bytes(_dataName, data));
  }
  final manifest = <String, Object?>{
    'format': backupFormat,
    'formatVersion': backupFormatVersion,
    'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'appVersion': backupAppVersion,
    'schemaVersion': db.schemaVersion,
    'sha256': sha,
    'encrypted': kdf != null,
    'kdf': kdf,
  };
  archive.addFile(ArchiveFile.string(_manifestName, const JsonEncoder.withIndent('  ').convert(manifest)));
  return ZipEncoder().encodeBytes(archive);
}

/// Contenu lu et vérifié d'une sauvegarde, prêt à être restauré.
class BackupPreview {
  const BackupPreview({
    required this.createdAt,
    required this.appVersion,
    required this.schemaVersion,
    required this.encrypted,
    required this.shaOk,
    required this.tables,
  });

  final DateTime createdAt;
  final String appVersion;
  final int schemaVersion;
  final bool encrypted;

  /// Empreinte SHA-256 vérifiée (toujours vrai : sinon [readBackup] lève une erreur).
  final bool shaOk;

  /// Lignes de chaque table, telles qu'écrites dans `data.json`.
  final Map<String, List<Map<String, dynamic>>> tables;

  /// Nombre de lignes par table.
  Map<String, int> get counts => {for (final t in backupTables) t: tables[t]?.length ?? 0};
}

/// Vrai si le fichier est une sauvegarde chiffrée (pour demander le mot de passe).
bool isEncryptedBackup(Uint8List bytes) => _readManifest(_unzip(bytes))['encrypted'] == true;

Archive _unzip(Uint8List bytes) {
  try {
    final a = ZipDecoder().decodeBytes(bytes, verify: true);
    if (a.findFile(_manifestName) == null) {
      throw const BackupFormatException('Ce fichier n’est pas une sauvegarde Budget (manifest.json absent).');
    }
    return a;
  } on BackupFormatException {
    rethrow;
  } catch (_) {
    throw const BackupFormatException('Fichier illisible : ce n’est pas une archive de sauvegarde valide.');
  }
}

Map<String, dynamic> _readManifest(Archive a) {
  try {
    final m = jsonDecode(utf8.decode(a.findFile(_manifestName)!.content));
    if (m is Map<String, dynamic> && m['format'] == backupFormat) return m;
  } catch (_) {
    // traité ci-dessous
  }
  throw const BackupFormatException('Manifeste de sauvegarde invalide.');
}

/// Lit et vérifie une sauvegarde. Lève [BackupFormatException] (message en français) si :
/// archive invalide, mot de passe manquant ou faux, empreinte SHA-256 différente,
/// ou sauvegarde faite par une version plus récente de l'appli.
Future<BackupPreview> readBackup(Uint8List bytes, {String? password}) async {
  final archive = _unzip(bytes);
  final m = _readManifest(archive);

  final formatVersion = m['formatVersion'];
  if (formatVersion is! int || formatVersion > backupFormatVersion) {
    throw const BackupFormatException(
        'Cette sauvegarde a été créée par une version plus récente de l’appli. Mettez l’appli à jour.');
  }
  final schemaVersion = m['schemaVersion'];
  if (schemaVersion is! int) throw const BackupFormatException('Manifeste de sauvegarde invalide.');
  if (schemaVersion > supportedSchemaVersion) {
    throw BackupFormatException('Cette sauvegarde utilise le schéma $schemaVersion, plus récent que celui de '
        'l’appli ($supportedSchemaVersion). Mettez l’appli à jour avant de restaurer.');
  }

  final encrypted = m['encrypted'] == true;
  Uint8List data;
  if (encrypted) {
    if (password == null || password.isEmpty) {
      throw const BackupFormatException('Cette sauvegarde est protégée : saisissez son mot de passe.');
    }
    final enc = archive.findFile(_encName);
    final kdf = m['kdf'];
    if (enc == null || kdf is! Map<String, dynamic>) {
      throw const BackupFormatException('Sauvegarde chiffrée incomplète.');
    }
    final KdfParams params;
    try {
      params = KdfParams.fromJson(kdf);
    } on FormatException {
      throw const BackupFormatException('Paramètres de chiffrement invalides.');
    }
    try {
      data = await decryptWithPassword(enc.content, password, params);
    } on WrongPasswordException {
      throw const BackupFormatException('Mot de passe incorrect (ou sauvegarde altérée).');
    }
  } else {
    final f = archive.findFile(_dataName);
    if (f == null) throw const BackupFormatException('Sauvegarde incomplète : data.json absent.');
    data = f.content;
  }

  if (crypto.sha256.convert(data).toString() != m['sha256']) {
    throw const BackupFormatException(
        'Sauvegarde endommagée : l’empreinte de contrôle (SHA-256) ne correspond pas.');
  }

  final Map<String, List<Map<String, dynamic>>> tables;
  try {
    final decoded = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
    final raw = decoded['tables'] as Map<String, dynamic>;
    tables = {
      for (final t in backupTables)
        t: [for (final r in (raw[t] as List? ?? const [])) Map<String, dynamic>.from(r as Map)],
    };
  } catch (_) {
    throw const BackupFormatException('Contenu de la sauvegarde invalide (data.json).');
  }

  return BackupPreview(
    createdAt: DateTime.tryParse('${m['createdAt']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
    appVersion: '${m['appVersion'] ?? '?'}',
    schemaVersion: schemaVersion,
    encrypted: encrypted,
    shaOk: true,
    tables: tables,
  );
}

/// Remplace TOUT le contenu de la base par celui de la sauvegarde, en une transaction.
/// Les réglages `security.*` de l'appareil sont conservés.
///
/// L'appelant doit d'abord faire une sauvegarde de sécurité
/// ([safetyBackupBeforeRestore]).
Future<void> restoreBackup(AppDatabase db, BackupPreview preview) async {
  final specs = _specs(db);
  // Conversion avant la transaction : une ligne invalide n'efface rien.
  final rows = <String, List<Insertable<dynamic>>>{};
  try {
    for (final t in backupTables) {
      var list = preview.tables[t] ?? const [];
      if (t == 'settings') {
        list = list.where((s) => !'${s['key']}'.startsWith(securitySettingsPrefix)).toList();
      }
      rows[t] = [for (final r in list) specs[t]!.fromJson(r, serializer: _serializer)];
    }
  } catch (e) {
    throw BackupFormatException('Contenu de la sauvegarde invalide : $e');
  }

  await db.transaction(() async {
    // Les clés étrangères ne sont vérifiées qu'à la fin de la transaction.
    await db.customStatement('PRAGMA defer_foreign_keys = ON');
    // Suppression : enfants d'abord.
    await db.delete(db.budgets).go();
    await db.delete(db.transactions).go();
    await db.delete(db.transfers).go();
    await db.delete(db.recurringRules).go();
    await db.customStatement('UPDATE categories SET parent_id = NULL');
    await db.delete(db.categories).go();
    await db.delete(db.accounts).go();
    await db.delete(db.rates).go();
    await (db.delete(db.settings)..where((s) => s.key.like('$securitySettingsPrefix%').not())).go();

    await db.batch((b) {
      for (final t in backupTables) {
        final list = rows[t]!;
        if (list.isEmpty) continue;
        b.insertAll(specs[t]!.table, list,
            mode: t == 'settings' ? InsertMode.insertOrReplace : InsertMode.insert);
      }
    });
  });
}

/// Écrit une sauvegarde de sécurité `avant-restauration-<horodatage>.budgetbackup`
/// dans [dir] (à appeler juste avant [restoreBackup]).
Future<File> safetyBackupBeforeRestore(
  AppDatabase db,
  Directory dir, {
  String? password,
  int iterations = defaultKdfIterations,
  DateTime? now,
}) async {
  final t = now ?? DateTime.now();
  final bytes = await exportBackup(db, password: password, iterations: iterations, now: t);
  await dir.create(recursive: true);
  return writeFileAtomically(File(p.join(dir.path, 'avant-restauration-${backupTimestamp(t)}$backupExtension')), bytes);
}

/// Écrit dans un fichier temporaire puis renomme (pas de fichier à moitié écrit).
Future<File> writeFileAtomically(File target, Uint8List bytes) async {
  final tmp = File('${target.path}.tmp');
  await tmp.writeAsBytes(bytes, flush: true);
  return tmp.rename(target.path);
}
