import 'package:material_ui/material_ui.dart';

/// Jetons de design partagés par tous les thèmes.
///
/// Toute l'interface lit ces valeurs (ThemeData, GlassCard, écrans) :
/// les modifier ici restyle toute l'application.
abstract final class FamiliarTokens {
  /// Rayon des cartes en verre (`.w { border-radius: 22px }`).
  static const double radiusCard = 22;

  /// Rayon des champs, menus, boîtes de dialogue.
  static const double radiusField = 14;

  /// Rayon « pilule » (puces, boutons).
  static const double radiusPill = 999;

  /// Espacements (grille de 4).
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 24;
  static const double space6 = 32;

  /// Marge interne des cartes (`.w { padding: 12px }`).
  static const EdgeInsets cardPadding = EdgeInsets.all(space3);

  /// Opacité de la bordure des cartes (`color-mix(ink 12%)`).
  static const double borderAlpha = .12;

  /// Opacité des halos du fond animé (`globalAlpha = .6`).
  static const double glowAlpha = .6;

  /// Voile par défaut sur un fond d'écran (25 %).
  static const int defaultVeil = 25;

  /// Ombre douce des cartes : `box-shadow: 0 10px 30px #0004`.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x44000000), offset: Offset(0, 10), blurRadius: 30),
  ];

  /// Durée des transitions courtes.
  static const Duration fast = Duration(milliseconds: 200);

  /// Durée de la transition entre thèmes choisis à la main.
  static const Duration themeChange = Duration(milliseconds: 300);

  /// Cadence maximale du fond animé (30 images/s).
  static const Duration backgroundFrame = Duration(milliseconds: 33);

  /// Police du texte : Inter, embarquée dans l'appli (assets/fonts, licence OFL).
  static const String textFamily = 'Inter';

  /// Police à chasse fixe (TTY) : JetBrains Mono embarquée (licence OFL), puis polices système.
  static const String monoFamily = 'JetBrainsMono';
  static const List<String> monoFallback = [
    'Cascadia Mono',
    'DejaVu Sans Mono',
    'Liberation Mono',
    'Roboto Mono',
    'Courier',
  ];
}
