import '../briefing.dart';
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

/// Thème par défaut : Briefing Champagne.
const String kDefaultThemeId = 'br-champagne';

/// Les 9 thèmes du tableau de bord Familiar Perso.
const List<FamiliarPalette> kFamiliarPalettes = [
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

/// Les 7 thèmes Briefing (un par accent) dans le style [look].
List<FamiliarPalette> briefingPalettes([BriefingLook look = BriefingLook.nocturne]) => [
  for (final a in BriefingAccent.values) briefingPalette(a, look),
];

/// Les 16 thèmes intégrés (Briefing en style Nocturne, puis Familiar),
/// dans l'ordre du bouton « Thème suivant ».
final List<FamiliarPalette> kBuiltinPalettes = [...briefingPalettes(), ...kFamiliarPalettes];

/// Thème intégré par identifiant (les thèmes Briefing dans le style [look]),
/// ou `null`.
FamiliarPalette? builtinPalette(String id, {BriefingLook look = BriefingLook.nocturne}) {
  final a = briefingAccentForId(id);
  if (a != null) return briefingPalette(a, look);
  for (final p in kFamiliarPalettes) {
    if (p.id == id) return p;
  }
  return null;
}
