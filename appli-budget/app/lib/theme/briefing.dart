import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart' show Brightness;

import 'contrast.dart';
import 'palette.dart';

// Thème « Briefing » : repris de l'appli Android Briefing (com.kiki.briefing).
// Valeurs lues dans les enums `ui/Accent` et `ui/Look` et dans les fonctions
// de dessin des cartes. Détail : THEME_BRIEFING.md.

/// Couleurs de texte et d'état communes de Briefing.
abstract final class BriefingInk {
  static const ink = Color(0xFFEEF0F7);
  static const mute = Color(0xFF8E95AB);
  static const danger = Color(0xFFFF7A93);
  static const ok = Color(0xFF7CE0B0);

  // Variante claire (Porcelaine) : Briefing n'a que des styles sombres.
  static const inkLight = Color(0xFF15171F);
  static const muteLight = Color(0xFF5A6075);
}

/// Accent : couleur principale + deux couleurs « plasma » pour les lueurs.
/// Les 7 accents de Briefing, dans le même ordre.
enum BriefingAccent {
  champagne('Champagne', Color(0xFFE9C98B), Color(0xFF9D7CFF), Color(0xFF5CE1E6)),
  neon('Néon', Color(0xFFFF5FD2), Color(0xFF7C5CFF), Color(0xFF00E5FF)),
  emeraude('Émeraude', Color(0xFF5EF0B0), Color(0xFF2FA8FF), Color(0xFFB4F06E)),
  braise('Braise', Color(0xFFFFA05A), Color(0xFFFF4F6D), Color(0xFFFFD36B)),
  ocean('Océan', Color(0xFF7FB8FF), Color(0xFF5B6CFF), Color(0xFF4FE3D0)),
  amethyste('Améthyste', Color(0xFFD3A6FF), Color(0xFF8B5CF6), Color(0xFFF0ABFC)),
  argent('Argent', Color(0xFFDDE3EE), Color(0xFF7D8AA8), Color(0xFFB8C6DE));

  const BriefingAccent(this.label, this.primary, this.plasma1, this.plasma2);
  final String label;
  final Color primary, plasma1, plasma2;

  /// Identifiant de thème : `br-champagne`, `br-neon`…
  String get themeId => 'br-$name';
}

/// Style de surface (« Look » dans Briefing).
/// - aurora : force des lueurs du fond ;
/// - glass : force du verre (reflets, liseré coloré) ;
/// - halo : lueur autour des titres ;
/// - flat : neumorphisme (ombres douces, pas de bordure).
enum BriefingLook {
  nocturne('Nocturne', 1.0, 1.0, 1.0, Color(0xFF07080D)),
  plasma('Plasma', 1.8, 0.8, 1.6, Color(0xFF05050A)),
  verre('Verre liquide', 1.2, 1.7, 0.6, Color(0xFF080A10)),
  neumorphisme('Neumorphisme', 0.25, 1.0, 0.35, Color(0xFF13151D), flat: true),
  // Ajout : style clair.
  porcelaine('Porcelaine', 0.55, 0.9, 0.0, Color(0xFFF1F2F6), brightness: Brightness.light);

  const BriefingLook(
    this.label,
    this.aurora,
    this.glass,
    this.halo,
    this.bg, {
    this.flat = false,
    this.brightness = Brightness.dark,
  });
  final String label;
  final double aurora, glass, halo;
  final Color bg;
  final bool flat;
  final Brightness brightness;

  bool get isLight => brightness == Brightness.light;

  static BriefingLook byName(String? name) =>
      BriefingLook.values.where((l) => l.name == name).firstOrNull ?? BriefingLook.nocturne;
}

/// Ce qu'un thème Briefing ajoute à une palette : recette des cartes,
/// du fond et des titres.
class BriefingStyle {
  const BriefingStyle({required this.accent, required this.look});
  final BriefingAccent accent;
  final BriefingLook look;

  /// Rayon des cartes (24) et de la carte « héros » (30).
  static const double cardRadius = 24;
  static const double heroRadius = 30;

  @override
  bool operator ==(Object other) => other is BriefingStyle && other.accent == accent && other.look == look;

  @override
  int get hashCode => Object.hash(accent, look);
}

/// Préfixe des identifiants de thèmes Briefing.
const String kBriefingPrefix = 'br-';

bool isBriefingId(String id) => id.startsWith(kBriefingPrefix);

BriefingAccent? briefingAccentForId(String id) {
  for (final a in BriefingAccent.values) {
    if (a.themeId == id) return a;
  }
  return null;
}

Color _blend(Color top, double a, Color base) => Color.alphaBlend(top.withValues(alpha: a), base);

/// Palette d'un thème Briefing (accent + style).
FamiliarPalette briefingPalette(BriefingAccent accent, [BriefingLook look = BriefingLook.nocturne]) {
  const white = Color(0xFFFFFFFF);
  final light = look.isLight;
  final bg = look.bg;
  final bg2 = light ? white : _blend(white, look.flat ? .045 : .055, bg);
  return FamiliarPalette(
    id: accent.themeId,
    label: accent.label,
    isLight: light,
    bg: bg,
    bg2: bg2,
    ink: light ? BriefingInk.inkLight : BriefingInk.ink,
    mute: light ? BriefingInk.muteLight : BriefingInk.mute,
    // Sur fond clair, l'accent est assombri jusqu'au contraste 3:1.
    acc: readableOn(accent.primary, bg, min: 3, also: [bg2]),
    w1: accent.plasma1,
    w2: accent.plasma2,
    w3: accent.primary,
    glass: light ? white.withValues(alpha: .72) : white.withValues(alpha: .06),
    glassBlur: look.flat ? 0 : 20,
    glassSaturation: 1.4,
    briefing: BriefingStyle(accent: accent, look: look),
  );
}

/// Couleurs proposées pour catégories et graphiques (celles de Briefing).
const List<Color> kBriefingChartColors = [
  Color(0xFFE9C98B),
  Color(0xFFFF7A93),
  Color(0xFF7CE0B0),
  Color(0xFF7FB8FF),
  Color(0xFFD3A6FF),
  Color(0xFFFFA05A),
  Color(0xFF5CE1E6),
  Color(0xFFFF5FD2),
  Color(0xFFB4F06E),
  Color(0xFFFFD36B),
  Color(0xFF9D7CFF),
  Color(0xFF4FE3D0),
];
