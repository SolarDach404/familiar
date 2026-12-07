// Design tokens du thème « Briefing ».
//
// Valeurs extraites de l'appli Android Briefing (com.kiki.briefing) :
// enums `ui/Accent` et `ui/Look`, et fonctions de dessin des cartes.
// Voir THEME_BRIEFING.md pour la méthode et le détail.
//
// Modifier CE fichier suffit à changer tout le style de l'appli :
// aucun écran ne contient de couleur en dur.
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
