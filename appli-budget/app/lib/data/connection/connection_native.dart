import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

const isDemo = false;

const _keyName = 'db_key_v1';

/// Clé aléatoire de 256 bits, créée au premier lancement et rangée dans le Keystore Android.
Future<String> _databaseKey() async {
  const storage = FlutterSecureStorage();
  var key = await storage.read(key: _keyName);
  if (key == null) {
    final rnd = Random.secure();
    key = List.generate(32, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await storage.write(key: _keyName, value: key);
  }
  return key;
}

/// Vrai si SQLite3MultipleCiphers (version chiffrante) est bien chargé.
bool hasCipher(Database db) => db.select('PRAGMA cipher;').isNotEmpty;

Future<QueryExecutor> openConnection() async {
  final dir = await getApplicationSupportDirectory();
  final file = File(p.join(dir.path, 'budget.db'));
  final key = await _databaseKey();
  return NativeDatabase.createInBackground(
    file,
    setup: (db) {
      if (!hasCipher(db)) {
        throw StateError('SQLite chiffré (sqlite3mc) absent : base non ouverte pour protéger tes données.');
      }
      db.execute("PRAGMA hexkey = '$key';");
      // Vérifie que la clé ouvre bien la base (erreur claire sinon).
      db.select('SELECT count(*) FROM sqlite_master;');
    },
  );
}

/// Secret aléatoire (256 bits) propre à ce téléphone, gardé par le Keystore : chiffre les
/// sauvegardes automatiques et de sécurité (elles ne se restaurent que sur ce téléphone).
Future<String> deviceBackupSecret() async {
  const storage = FlutterSecureStorage();
  var key = await storage.read(key: 'backup_key_v1');
  if (key == null) {
    final rnd = Random.secure();
    key = List.generate(32, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await storage.write(key: 'backup_key_v1', value: key);
  }
  return key;
}
