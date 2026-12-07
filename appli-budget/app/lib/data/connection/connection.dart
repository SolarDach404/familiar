/// Ouverture de la base : chiffrée sur téléphone, démo en mémoire sur le web (captures d'écran).
library;

export 'connection_native.dart' if (dart.library.js_interop) 'connection_web.dart';
