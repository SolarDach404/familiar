import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Fichier choisi par l'utilisateur, lu en mémoire.
typedef PickedFile = ({String name, Uint8List bytes});

/// Ouvre le sélecteur Android, lit le fichier, puis efface la copie que le sélecteur
/// laisse dans le cache de l'appli (une sauvegarde ne doit jamais traîner en clair).
Future<PickedFile?> pickFileBytes({FileType type = FileType.any, List<String>? extensions}) async {
  try {
    final f = await FilePicker.pickFile(type: type, allowedExtensions: extensions);
    if (f == null) return null;
    return (name: f.name, bytes: await f.readAsBytes());
  } finally {
    if (!kIsWeb) {
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (_) {
        // rien à effacer ou plateforme sans cache
      }
    }
  }
}
