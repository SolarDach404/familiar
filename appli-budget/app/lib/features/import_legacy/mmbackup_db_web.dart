import 'dart:typed_data';

import 'mmbackup_reader.dart' show BackupError;

typedef SqlQuery = List<Map<String, Object?>> Function(String sql);

/// Démo web : l'import .mmbackup n'existe que sur Android.
Future<T> withReadOnlyDb<T>(Uint8List dbBytes, T Function(SqlQuery q) body, {Object? tempDir}) async =>
    throw BackupError('Import disponible seulement dans l\'appli Android.');
