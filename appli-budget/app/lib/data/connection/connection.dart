// Ouverture de la base : chiffrée sur Android, en mémoire sur le web (démo).
export 'unsupported.dart'
    if (dart.library.io) 'native.dart'
    if (dart.library.js_interop) 'web.dart';
