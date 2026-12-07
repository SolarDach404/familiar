import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'theme_settings.dart';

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
