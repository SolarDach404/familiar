import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

const _keyName = 'db_key_v1';
bool _encrypted = false;

/// Vrai si la base ouverte est la version chiffrée (SQLite3MultipleCiphers).
bool get databaseIsEncrypted => _encrypted;

/// Ouvre `budget.db` chiffrée. La clé (256 bits aléatoires) est rangée dans
/// le Keystore Android via flutter_secure_storage, jamais dans un fichier.
Future<QueryExecutor> openConnection() async {
  const storage = FlutterSecureStorage();
  var key = await storage.read(key: _keyName);
  if (key == null) {
    final rnd = Random.secure();
    key = base64UrlEncode(List.generate(32, (_) => rnd.nextInt(256)));
    await storage.write(key: _keyName, value: key);
  }
  final dir = await getApplicationSupportDirectory();
  final file = File('${dir.path}/budget.db');
  _encrypted = true;
  final k = key;
  return NativeDatabase.createInBackground(file, setup: (db) {
    // Vérifie que la version chiffrée de SQLite est bien chargée.
    final cipher = db.select('PRAGMA cipher');
    if (cipher.isEmpty) {
      throw StateError('SQLite chiffré introuvable : base non ouverte.');
    }
    db.execute("PRAGMA key = '${k.replaceAll("'", "''")}'");
    // Lecture test : échoue si la clé est mauvaise.
    db.select('SELECT count(*) FROM sqlite_master');
  });
}
