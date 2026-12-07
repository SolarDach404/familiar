import 'package:drift/drift.dart';

Future<QueryExecutor> openConnection() =>
    throw UnsupportedError('Plateforme non prise en charge');

/// Vrai si la base ouverte est la version chiffrée (SQLite3MultipleCiphers).
bool get databaseIsEncrypted => false;
