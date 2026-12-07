import 'dart:ui' show Color;

import 'briefing.dart';
import 'color_math.dart';

/// Les 8 jetons de couleur d'un thème, dans l'ordre du tableau de bord
/// (`TOKENS` de app.js) : bg, bg2, ink, mute, acc, w1, w2, w3.
const List<String> kPaletteTokens = ['bg', 'bg2', 'ink', 'mute', 'acc', 'w1', 'w2', 'w3'];

/// Palette d'un thème « Familiar ».
///
/// Reprend les variables CSS `--bg`, `--bg2`, `--ink`, `--mute`, `--acc`,
/// `--w1..3` et `--glass` de `style.css`, plus le flou/saturation du verre
/// (`backdrop-filter`) et la police (`--font`).
class FamiliarPalette {
  const FamiliarPalette({
    required this.id,
    required this.label,
    required this.isLight,
    required this.bg,
    required this.bg2,
    required this.ink,
    required this.mute,
    required this.acc,
    required this.w1,
    required this.w2,
    required this.w3,
    required this.glass,
    this.mono = false,
    this.glassBlur = 18,
    this.glassSaturation = 1.3,
    this.cardBorderWidth = 1,
    this.cardBorderColor,
    this.briefing,
  });

  /// Identifiant stable (`calm`, `nuit`, …, `perso`).
  final String id;

  /// Nom affiché (français).
  final String label;

  /// Thème clair (`color-scheme: light`).
  final bool isLight;

  final Color bg, bg2, ink, mute, acc, w1, w2, w3;

  /// Couleur du verre des cartes (`--glass`).
  final Color glass;

  /// Police à chasse fixe (thème TTY).
  final bool mono;

  /// `backdrop-filter: blur(…)` en pixels logiques.
  final double glassBlur;

  /// `backdrop-filter: saturate(…)` (1 = neutre).
  final double glassSaturation;

  /// Épaisseur de la bordure des cartes (2 px pour Contraste).
  final double cardBorderWidth;

  /// Couleur imposée de la bordure (sinon ink à 12 %).
  final Color? cardBorderColor;

  /// Thème Briefing : recette des cartes, du fond et des titres (sinon `null`).
  final BriefingStyle? briefing;

  /// Les 8 couleurs dans l'ordre des jetons.
  List<Color> get colors => [bg, bg2, ink, mute, acc, w1, w2, w3];

  /// Les 8 couleurs en `#rrggbb` minuscules (ordre des jetons).
  List<String> get hexes => colors.map(hexFromColor).toList();

  /// Couleurs des halos du fond animé.
  List<Color> get glows => [w1, w2, w3];

  /// Construit le thème « Perso » à partir de 8 couleurs `#rrggbb`,
  /// comme `applyCustom()` : verre = bg2 à 60 %, clair/sombre selon `lum(bg)`.
  factory FamiliarPalette.custom(List<String> hex) {
    assert(hex.length == 8 && hex.every(isHex6));
    final c = hex.map((h) => colorFromHex(h.toLowerCase())).toList();
    return FamiliarPalette(
      id: 'perso',
      label: 'Perso',
      isLight: perceivedLum(hex[0]) > .5,
      bg: c[0],
      bg2: c[1],
      ink: c[2],
      mute: c[3],
      acc: c[4],
      w1: c[5],
      w2: c[6],
      w3: c[7],
      // color-mix(in srgb, bg2 60%, transparent)
      glass: c[1].withValues(alpha: .6),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FamiliarPalette &&
      other.id == id &&
      other.glass == glass &&
      other.mono == mono &&
      other.glassBlur == glassBlur &&
      other.glassSaturation == glassSaturation &&
      other.briefing == briefing &&
      _sameColors(other.colors, colors);

  @override
  int get hashCode => Object.hash(id, Object.hashAll(colors), glass, mono, briefing);

  static bool _sameColors(List<Color> a, List<Color> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
