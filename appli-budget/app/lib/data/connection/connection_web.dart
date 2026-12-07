import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

/// Sur le web, l'appli tourne en mode démo (données inventées, en mémoire).
const isDemo = true;

Future<QueryExecutor> openConnection() async {
  final sqlite = await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));
  sqlite.registerVirtualFileSystem(InMemoryFileSystem(), makeDefault: true);
  return WasmDatabase.inMemory(sqlite);
}

/// Démo web : pas de sauvegarde automatique.
Future<String> deviceBackupSecret() async => 'demo';
