import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'briefing.dart';
import 'palette.dart';

/// Luminance relative WCAG 2.x d'une couleur (0 = noir, 1 = blanc).
/// L'alpha est ignoré.
double relativeLuminance(Color c) {
  double ch(double v) => v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// Rapport de contraste WCAG entre deux couleurs (1 à 21).
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a), lb = relativeLuminance(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Contraste minimal de [c] contre chacun des [backgrounds].
double minContrast(Color c, Iterable<Color> backgrounds) =>
    backgrounds.map((b) => contrastRatio(c, b)).reduce(math.min);

/// Ajuste la luminosité (TSL) de [c] jusqu'à obtenir un contraste ≥ [min]
/// contre [bg] (et contre chaque couleur de [also], s'il y en a).
///
/// La teinte et la saturation sont conservées. On éclaircit sur fond sombre,
/// on assombrit sur fond clair ; si ce sens ne suffit pas, on essaie l'autre.
/// Si le contraste est déjà suffisant, [c] est renvoyée telle quelle.
Color readableOn(Color c, Color bg, {double min = 3.0, List<Color> also = const []}) {
  final bgs = [bg, ...also];
  if (minContrast(c, bgs) >= min) return c;
  final hsl = HSLColor.fromColor(c.withValues(alpha: 1));
  final darkBg = relativeLuminance(bg) < 0.18;
  Color? search(double dir) {
    for (var l = hsl.lightness; l >= 0 && l <= 1; l += dir * 0.01) {
      final cand = hsl.withLightness(l.clamp(0.0, 1.0)).toColor();
      if (minContrast(cand, bgs) >= min) return cand.withValues(alpha: c.a);
    }
    return null;
  }

  final r = search(darkBg ? 1 : -1) ?? search(darkBg ? -1 : 1);
  if (r != null) return r;
  // Impossible d'atteindre la cible : noir ou blanc, le plus contrasté.
  const white = Color(0xFFFFFFFF), black = Color(0xFF000000);
  return minContrast(white, bgs) >= minContrast(black, bgs) ? white : black;
}

/// Palette de 12 couleurs distinctes pour catégories et graphiques,
/// lisibles (contraste ≥ [min]) sur bg et bg2 du thème.
///
/// La première couleur est l'accent ; les suivantes tournent sur le cercle
/// chromatique par pas de 150° (bien séparées deux à deux).
List<Color> chartPalette(FamiliarPalette p, {double min = 3.0, int count = 12}) {
  // Briefing : ses propres couleurs, ajustées au fond (Porcelaine).
  if (p.briefing != null && count <= kBriefingChartColors.length) {
    final out = <Color>[];
    for (final c in [p.acc, ...kBriefingChartColors.where((c) => c != p.briefing!.accent.primary)]) {
      final r = readableOn(c, p.bg, min: min, also: [p.bg2]);
      if (!out.contains(r)) out.add(r);
      if (out.length == count) return out;
    }
  }
  final acc = HSLColor.fromColor(p.acc);
  final sat = p.id == 'contraste' ? 1.0 : 0.65;
  final light = p.isLight ? 0.42 : 0.62;
  final out = <Color>[
    readableOn(p.acc, p.bg, min: min, also: [p.bg2]),
  ];
  for (var i = 1; i < count; i++) {
    // 150° puis petit décalage tous les 12 pas pour éviter les doublons.
    final hue = (acc.hue + i * 150 + (i ~/ 12) * 15) % 360;
    final l = light + ((i % 3) - 1) * 0.06;
    final c = HSLColor.fromAHSL(1, hue, sat, l.clamp(0.0, 1.0)).toColor();
    out.add(readableOn(c, p.bg, min: min, also: [p.bg2]));
  }
  return out;
}
