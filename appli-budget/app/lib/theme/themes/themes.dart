import '../palette.dart';
import 'braise.dart';
import 'calm.dart';
import 'contraste.dart';
import 'foret.dart';
import 'nuit.dart';
import 'ocean.dart';
import 'papier.dart';
import 'rose.dart';
import 'tty.dart';

export 'braise.dart';
export 'calm.dart';
export 'contraste.dart';
export 'foret.dart';
export 'nuit.dart';
export 'ocean.dart';
export 'papier.dart';
export 'rose.dart';
export 'tty.dart';

/// Identifiant du thème personnalisé.
const String kPersoThemeId = 'perso';

/// Thème par défaut.
const String kDefaultThemeId = 'calm';

/// Les 9 thèmes intégrés, dans l'ordre du bouton « Thème suivant ».
const List<FamiliarPalette> kBuiltinPalettes = [
  calmPalette,
  nuitPalette,
  papierPalette,
  braisePalette,
  ttyPalette,
  oceanPalette,
  foretPalette,
  rosePalette,
  contrastePalette,
];

/// Thème intégré par identifiant, ou `null`.
FamiliarPalette? builtinPalette(String id) {
  for (final p in kBuiltinPalettes) {
    if (p.id == id) return p;
  }
  return null;
}
