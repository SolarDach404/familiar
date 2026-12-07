import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

/// Web = démo uniquement (captures d'écran). Base en mémoire, rien n'est gardé.
Future<QueryExecutor> openConnection() async {
  final sqlite3 = await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));
  sqlite3.registerVirtualFileSystem(InMemoryFileSystem(), makeDefault: true);
  return WasmDatabase(sqlite3: sqlite3, path: '/budget.db');
}

bool get databaseIsEncrypted => false;
