import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'theme_settings.dart';
import 'tokens.dart';

/// Tire un trio d'accent des teintes dominantes d'une image.
/// Histogramme de teintes (24 cases) pondéré par la saturation ; les trois
/// teintes les plus présentes et assez éloignées deviennent l'accent et les
/// deux lueurs, avec la luminosité et la saturation de Briefing.
Future<AccentColors?> paletteFromImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 96);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  frame.image.dispose();
  if (data == null) return null;
  return paletteFromRgba(data.buffer.asUint8List());
}

AccentColors? paletteFromRgba(Uint8List rgba) {
  const bins = 24;
  final weight = List<double>.filled(bins, 0);
  final sumHue = List<double>.filled(bins, 0);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final c = Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
    final h = HSVColor.fromColor(c);
    if (h.saturation < 0.18 || h.value < 0.15) continue; // gris, noirs
    final w = h.saturation * h.value;
    final b = (h.hue / 360 * bins).floor() % bins;
    weight[b] += w;
    sumHue[b] += h.hue * w;
  }
  final order = List.generate(bins, (i) => i)..sort((a, b) => weight[b].compareTo(weight[a]));
  final picked = <double>[];
  for (final b in order) {
    if (weight[b] == 0) break;
    final hue = sumHue[b] / weight[b];
    if (picked.every((p) => _hueDist(p, hue) >= 40)) picked.add(hue);
    if (picked.length == 3) break;
  }
  if (picked.isEmpty) return null;
  while (picked.length < 3) {
    picked.add((picked.first + 120.0 * picked.length) % 360);
  }
  Color c(double hue, double l) => HSLColor.fromAHSL(1, hue, 0.8, l).toColor();
  return AccentColors(c(picked[0], 0.72), c(picked[1], 0.62), c(picked[2], 0.62));
}

double _hueDist(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

/// Thème Familiar tiré d'une photo, comme `themeFromWallpaper()` du dashboard :
/// image réduite à 24 × 24, 12 cases de teinte pondérées par saturation × valeur.
Future<FamiliarPalette?> familiarFromImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 24, targetHeight: 24);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  frame.image.dispose();
  if (data == null) return null;
  return familiarFromRgba(data.buffer.asUint8List());
}

FamiliarPalette familiarFromRgba(Uint8List d) {
  final bins = List<double>.filled(12, 0);
  for (var i = 0; i + 3 < d.length; i += 4) {
    final r = d[i] / 255, g = d[i + 1] / 255, b = d[i + 2] / 255;
    final mx = [r, g, b].reduce((a, c) => a > c ? a : c);
    final mn = [r, g, b].reduce((a, c) => a < c ? a : c);
    final s = mx > 0 ? (mx - mn) / mx : 0.0;
    if (s < .25 || mx < .2) continue;
    final double hu = mx == r
        ? ((g - b) / (mx - mn)) % 6
        : mx == g
            ? (b - r) / (mx - mn) + 2
            : (r - g) / (mx - mn) + 4;
    bins[(((hu * 60) % 360 + 360) % 360 / 30).floor() % 12] += s * mx;
  }
  final order = List.generate(12, (i) => i)..sort((p, q) => bins[q].compareTo(bins[p]));
  final h1 = bins[order[0]] > 0 ? order[0] * 30.0 + 15 : 220.0;
  final h2 = bins[order[1]] > 0 ? order[1] * 30.0 + 15 : h1 + 40;
  return familiarFromHues(h1, h2);
}
