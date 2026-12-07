import 'dart:typed_data';

import 'package:sqlite3/common.dart';

/// Sur le web (démo), l'import de sauvegarde n'est pas disponible.
(CommonDatabase, void Function()) openLegacyDb(Uint8List bytes) =>
    throw UnsupportedError('Import disponible seulement sur Android.');
