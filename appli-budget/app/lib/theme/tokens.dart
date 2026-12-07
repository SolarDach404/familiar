// Design tokens du thème « Briefing ».
//
// Valeurs extraites de l'appli Android Briefing (com.kiki.briefing) :
// enums `ui/Accent` et `ui/Look`, et fonctions de dessin des cartes.
// Voir THEME_BRIEFING.md pour la méthode et le détail.
//
// Modifier CE fichier suffit à changer tout le style de l'appli :
// aucun écran ne contient de couleur en dur.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

/// Couleurs de texte et d'état communes (Briefing).
abstract final class BriefingInk {
  static const ink = Color(0xFFEEF0F7); // texte principal
  static const mute = Color(0xFF8E95AB); // texte secondaire
  static const danger = Color(0xFFFF7A93); // dépenses, alertes
  static const ok = Color(0xFF7CE0B0); // revenus, réussite
  static const panel = Color(0xE60B0C12); // fond des panneaux opaques (90 %)

  // Variante claire (ajout : Briefing n'a que des styles sombres).
  static const inkLight = Color(0xFF15171F);
  static const muteLight = Color(0xFF5A6075);
  static const dangerLight = Color(0xFFC2183F);
  static const okLight = Color(0xFF0F7A4E);
}

/// Accent : une couleur principale + deux couleurs « plasma » pour les lueurs.
/// Les 7 accents de Briefing, dans le même ordre.
enum Accent {
  champagne('Champagne', Color(0xFFE9C98B), Color(0xFF9D7CFF), Color(0xFF5CE1E6)),
  neon('Néon', Color(0xFFFF5FD2), Color(0xFF7C5CFF), Color(0xFF00E5FF)),
  emeraude('Émeraude', Color(0xFF5EF0B0), Color(0xFF2FA8FF), Color(0xFFB4F06E)),
  braise('Braise', Color(0xFFFFA05A), Color(0xFFFF4F6D), Color(0xFFFFD36B)),
  ocean('Océan', Color(0xFF7FB8FF), Color(0xFF5B6CFF), Color(0xFF4FE3D0)),
  amethyste('Améthyste', Color(0xFFD3A6FF), Color(0xFF8B5CF6), Color(0xFFF0ABFC)),
  argent('Argent', Color(0xFFDDE3EE), Color(0xFF7D8AA8), Color(0xFFB8C6DE));

  const Accent(this.label, this.primary, this.plasma1, this.plasma2);
  final String label;
  final Color primary;
  final Color plasma1;
  final Color plasma2;
}

/// Style de surface (« Look » dans Briefing).
/// - aurora : intensité des lueurs du fond ;
/// - glass : intensité du verre (reflets et liseré accentué) ;
/// - glow : intensité du halo lumineux autour des titres et de l'accent ;
/// - glassy : cartes en verre liquide ; flat : neumorphisme (ombres douces).
enum Look {
  nocturne('Nocturne', 1.0, 1.0, 1.0, Color(0xFF07080D)),
  plasma('Plasma', 1.8, 0.8, 1.6, Color(0xFF05050A)),
  verre('Verre liquide', 1.2, 1.7, 0.6, Color(0xFF080A10), glassy: true),
  neumorph('Neumorphisme', 0.25, 1.0, 0.35, Color(0xFF13151D), flat: true),
  // Ajout pour le mode clair et « suivre le système ».
  porcelaine('Porcelaine', 0.55, 0.9, 0.0, Color(0xFFF1F2F6),
      brightness: Brightness.light);

  const Look(this.label, this.aurora, this.glass, this.glow, this.bg,
      {this.glassy = false, this.flat = false, this.brightness = Brightness.dark});
  final String label;
  final double aurora;
  final double glass;
  final double glow;
  final Color bg;
  final bool glassy;
  final bool flat;
  final Brightness brightness;

  bool get isDark => brightness == Brightness.dark;
}

/// Mesures communes (dp).
abstract final class Metrics {
  static const cardRadius = 24.0; // cartes standard
  static const heroRadius = 30.0; // carte « héros » (solde de l'accueil)
  static const pill = 999.0; // puces et boutons
  static const gap = 12.0;
  static const pad = 16.0;
  static const blur = 26.0; // ombre principale des cartes
  static const accentBlur = 36.0; // halo coloré des cartes
}

/// Palette proposée pour les catégories (ajustée au contraste du fond).
const categoryPalette = <Color>[
  Color(0xFFE9C98B), Color(0xFFFF7A93), Color(0xFF7CE0B0), Color(0xFF7FB8FF),
  Color(0xFFD3A6FF), Color(0xFFFFA05A), Color(0xFF5CE1E6), Color(0xFFFF5FD2),
  Color(0xFFB4F06E), Color(0xFFFFD36B), Color(0xFF9D7CFF), Color(0xFF4FE3D0),
  Color(0xFF2FA8FF), Color(0xFFF0ABFC), Color(0xFFB8C6DE), Color(0xFFFF4F6D),
];

/// Palette d'un thème du dashboard Familiar Perso : les 8 couleurs de
/// `familiar-perso/src/style.css`, dans l'ordre du code `FD-`
/// (bg, bg2, ink, mute, acc, w1, w2, w3).
@immutable
class FamiliarPalette {
  const FamiliarPalette(this.bg, this.bg2, this.ink, this.mute, this.acc,
      this.w1, this.w2, this.w3,
      {this.mono = false});

  /// Depuis 8 couleurs dans l'ordre du code `FD-`.
  factory FamiliarPalette.fromList(List<Color> c, {bool mono = false}) =>
      FamiliarPalette(c[0], c[1], c[2], c[3], c[4], c[5], c[6], c[7],
          mono: mono);

  final Color bg; // fond
  final Color bg2; // surface (verre dépoli)
  final Color ink; // texte
  final Color mute; // texte secondaire
  final Color acc; // accent
  final Color w1, w2, w3; // lueurs du fond animé
  final bool mono; // police monospace (TTY)

  List<Color> get colors => [bg, bg2, ink, mute, acc, w1, w2, w3];

  /// Sombre si le fond est sombre (comme `color-scheme` du dashboard).
  bool get isDark => bg.computeLuminance() < 0.4;

  @override
  bool operator ==(Object other) =>
      other is FamiliarPalette &&
      other.mono == mono &&
      listEquals(other.colors, colors);
  @override
  int get hashCode => Object.hash(Object.hashAll(colors), mono);
}

/// Les 9 thèmes du dashboard Familiar Perso (valeurs relues dans style.css ;
/// Contraste vient du cahier des charges PROMPT_FINAL.md).
enum FamiliarTheme {
  calm('Calm', FamiliarPalette(Color(0xFF0F0F0E), Color(0xFF1A1A18), Color(0xFFF5F5F2), Color(0xFF9B9B93), Color(0xFFD83C30), Color(0xFF2B1511), Color(0xFF1B1B1A), Color(0xFF3A1A16))),
  nuit('Nuit', FamiliarPalette(Color(0xFF0E1118), Color(0xFF1A2030), Color(0xFFE8ECF4), Color(0xFF8590A6), Color(0xFF5EEAD4), Color(0xFF1F4E79), Color(0xFF5B2A86), Color(0xFF0F766E))),
  papier('Papier', FamiliarPalette(Color(0xFFEFE9DC), Color(0xFFFBF8F1), Color(0xFF26231E), Color(0xFF756E60), Color(0xFF2848D8), Color(0xFFF5C9A8), Color(0xFFC9D7F2), Color(0xFFE8DCB8))),
  braise('Braise', FamiliarPalette(Color(0xFF160B08), Color(0xFF2A1510), Color(0xFFF7E8DC), Color(0xFFB38B78), Color(0xFFFF8A3D), Color(0xFF7A1F12), Color(0xFFB4491A), Color(0xFF3B0F2A))),
  tty('TTY', FamiliarPalette(Color(0xFF020A04), Color(0xFF06150A), Color(0xFFB7F5C4), Color(0xFF4F8A5D), Color(0xFF39FF6A), Color(0xFF03240E), Color(0xFF064D1C), Color(0xFF021A09), mono: true)),
  ocean('Océan', FamiliarPalette(Color(0xFF06141F), Color(0xFF0D2A3D), Color(0xFFE6F4FB), Color(0xFF7FA6BD), Color(0xFF35C2D8), Color(0xFF0B4A6B), Color(0xFF1A7A8C), Color(0xFF08243A))),
  foret('Forêt', FamiliarPalette(Color(0xFF0A140D), Color(0xFF15281A), Color(0xFFE8F3E6), Color(0xFF86A88A), Color(0xFF7BD36B), Color(0xFF1D5A2C), Color(0xFF3B7F3A), Color(0xFF0C2A16))),
  rose('Rose', FamiliarPalette(Color(0xFFF6E9EE), Color(0xFFFFF6F8), Color(0xFF3A2530), Color(0xFF8A6D79), Color(0xFFD6336C), Color(0xFFF4B6C8), Color(0xFFD9C2F2), Color(0xFFF7D9C4))),
  contraste('Contraste', FamiliarPalette(Color(0xFF000000), Color(0xFF101010), Color(0xFFFFFFFF), Color(0xFFE0E0E0), Color(0xFFFFE600), Color(0xFF000000), Color(0xFF000000), Color(0xFF000000)));

  const FamiliarTheme(this.label, this.palette);
  final String label;
  final FamiliarPalette palette;
}

/// Fonds d'écran intégrés (copiés depuis familiar-perso/src/wallpapers).
enum Wallpaper {
  none('Aucun', null),
  topographie('Topographie', 'assets/wallpapers/topographie.jpg'),
  vagues('Vagues noires', 'assets/wallpapers/vagues-noires.jpg');

  const Wallpaper(this.label, this.asset);
  final String label;
  final String? asset;
}
