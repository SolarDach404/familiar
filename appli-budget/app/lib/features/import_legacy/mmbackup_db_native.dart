import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'mmbackup_reader.dart' show BackupError, dbName;

/// Exécute une requête SQL en lecture et renvoie les lignes.
typedef SqlQuery = List<Map<String, Object?>> Function(String sql);

/// Écrit la base dans un dossier temporaire, l'ouvre en LECTURE SEULE, appelle [body],
/// puis ferme et supprime toujours le dossier.
Future<T> withReadOnlyDb<T>(Uint8List dbBytes, T Function(SqlQuery q) body, {Directory? tempDir}) async {
  final dir = await (tempDir ?? Directory.systemTemp).createTemp('mmbackup_');
  try {
    final path = p.join(dir.path, dbName);
    await File(path).writeAsBytes(dbBytes, flush: true);
    final Database con;
    try {
      con = sqlite3.open(path, mode: OpenMode.readOnly);
    } catch (e) {
      throw BackupError('Base illisible : $e');
    }
    try {
      return body((sql) => [for (final r in con.select(sql)) Map<String, Object?>.of(r)]);
    } on SqliteException catch (e) {
      throw BackupError('Base corrompue ou format inconnu : ${e.message}');
    } finally {
      con.close();
    }
  } finally {
    await dir.delete(recursive: true);
  }
}
