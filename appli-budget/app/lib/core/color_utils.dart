import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Luminance relative WCAG 2.x.
double relativeLuminance(Color c) {
  double ch(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// Ratio de contraste WCAG entre deux couleurs opaques.
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a), lb = relativeLuminance(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Pose [top] (éventuellement transparent) sur [bottom] opaque.
Color composite(Color top, Color bottom) {
  final a = top.a;
  return Color.from(
    alpha: 1,
    red: top.r * a + bottom.r * (1 - a),
    green: top.g * a + bottom.g * (1 - a),
    blue: top.b * a + bottom.b * (1 - a),
  );
}

/// Éclaircit ou assombrit [c] jusqu'à atteindre [minRatio] contre [bg].
/// Sert pour les couleurs de catégories dans les graphiques.
Color ensureContrast(Color c, Color bg, {double minRatio = 3.0}) {
  if (contrastRatio(c, bg) >= minRatio) return c;
  final darkBg = relativeLuminance(bg) < 0.5;
  final hsl = HSLColor.fromColor(c);
  var l = hsl.lightness;
  for (var i = 0; i < 40; i++) {
    l = (l + (darkBg ? 0.025 : -0.025)).clamp(0.0, 1.0);
    final candidate = hsl.withLightness(l).toColor();
    if (contrastRatio(candidate, bg) >= minRatio) return candidate;
  }
  return darkBg ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
}

String colorToHex(Color c) {
  final v = c.toARGB32() & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Color? hexToColor(String s) {
  var h = s.trim().replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((x) => '$x$x').join();
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}
