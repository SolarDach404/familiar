import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Fond d'écran : intégré (asset) ou importé (fichier dans
/// `<documents>/wallpapers/`).
class Wallpaper {
  const Wallpaper.builtin(this.id, this.asset, this.label) : fileName = null;
  const Wallpaper.imported(this.id) : asset = null, fileName = id, label = 'Image importée';

  /// `b1`, `b2` pour les fonds intégrés ; nom du fichier pour les importés.
  final String id;
  final String? asset;
  final String? fileName;
  final String label;

  bool get isBuiltin => asset != null;
}

/// Identifiant spécial « aucun fond » (fond animé).
const String kNoWallpaper = 'none';

/// Nombre maximal de fonds importés.
const int kMaxImportedWallpapers = 8;

/// Fonds intégrés, toujours présents et non supprimables (comme `BUILTIN`).
const List<Wallpaper> kBuiltinWallpapers = [
  Wallpaper.builtin('b1', 'assets/wallpapers/vagues-noires.jpg', 'Vagues noires'),
  Wallpaper.builtin('b2', 'assets/wallpapers/topographie.jpg', 'Topographie'),
];

/// Fond affiché par défaut avec le thème Calm (remplace la photo Internet
/// du tableau de bord : rien n'est chargé depuis le réseau).
const Wallpaper kCalmDefaultWallpaper = Wallpaper.builtin('b1', 'assets/wallpapers/vagues-noires.jpg', 'Vagues noires');

/// Dossier des fonds importés (créé au besoin). Surchargeable en test.
final wallpaperDirProvider = FutureProvider<String>((ref) async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'wallpapers'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir.path;
});

/// Extensions d'image acceptées à l'import (décodables par Flutter).
const List<String> kWallpaperExtensions = ['jpg', 'jpeg', 'png', 'webp'];

/// Lit les octets d'un fond (asset ou fichier).
Future<Uint8List> readWallpaperBytes(Wallpaper w, String? dir) async {
  if (w.asset != null) {
    final data = await rootBundle.load(w.asset!);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
  return File(p.join(dir!, w.fileName!)).readAsBytes();
}
