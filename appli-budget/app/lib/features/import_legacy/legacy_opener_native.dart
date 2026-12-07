import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

/// Écrit la base extraite dans un dossier temporaire privé et l'ouvre en
/// LECTURE SEULE. Le second élément supprime le fichier temporaire.
(CommonDatabase, void Function()) openLegacyDb(Uint8List bytes) {
  final dir = Directory.systemTemp.createTempSync('mmbackup');
  final file = File('${dir.path}/MyFinance.db')..writeAsBytesSync(bytes);
  final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
  return (
    db,
    () {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  );
}
