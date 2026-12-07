import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'color_math.dart';

/// Codes de partage `FD-…` et générateurs de palettes, compatibles avec le
/// tableau de bord (`shareTheme`, `importTheme`, `surprise`,
/// `themeFromWallpaper` de app.js).

/// `"FD-" + btoa(JSON.stringify([bg, bg2, ink, mute, acc, w1, w2, w3]))`.
String exportThemeCode(List<String> hexes) {
  assert(hexes.length == 8);
  return 'FD-${base64Encode(utf8.encode(jsonEncode(hexes)))}';
}

/// Décode un code de thème (avec ou sans préfixe `FD-`, espaces tolérés
/// autour). Renvoie les 8 couleurs telles qu'écrites dans le code, ou `null`
/// si le code est invalide.
List<String>? importThemeCode(String raw) {
  try {
    var b64 = raw.trim();
    if (b64.startsWith('FD-')) b64 = b64.substring(3);
    // atob() tolère l'absence de « = » final : on le rajoute pour Dart.
    b64 = b64.replaceAll(RegExp(r'\s'), '');
    final pad = b64.length % 4;
    if (pad == 1) return null;
    if (pad > 0) b64 += '=' * (4 - pad);
    // atob() renvoie des octets « latin-1 » ; le JSON attendu est ASCII.
    final v = jsonDecode(latin1.decode(base64Decode(b64)));
    if (v is List && v.length == 8 && v.every((x) => x is String && isHex6(x))) {
      return v.cast<String>();
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// Port exact de `surprise()` : une teinte au hasard, un accent décalé.
List<String> surpriseColors(math.Random rnd) {
  final h = rnd.nextDouble() * 360;
  final d = h + 40 + rnd.nextDouble() * 120;
  return [
    hsl(h, 40, 7),
    hsl(h, 35, 13),
    hsl(h, 30, 93),
    hsl(h, 15, 62),
    hsl(d, 85, 62),
    hsl(h, 60, 25),
    hsl(d, 55, 22),
    hsl(h + 80, 50, 20),
  ];
}

/// Port exact de `themeFromWallpaper()` sur des pixels RGBA (24×24 attendus).
List<String> paletteFromRgba(Uint8List d) {
  final bins = Float32List(12);
  for (var i = 0; i + 3 < d.length; i += 4) {
    final r = d[i] / 255, g = d[i + 1] / 255, b = d[i + 2] / 255;
    final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
    final s = mx != 0 ? (mx - mn) / mx : 0.0;
    if (s < .25 || mx < .2) continue;
    final double hu;
    if (mx == r) {
      hu = jsMod((g - b) / (mx - mn), 6);
    } else if (mx == g) {
      hu = (b - r) / (mx - mn) + 2;
    } else {
      hu = (r - g) / (mx - mn) + 4;
    }
    bins[(jsMod(jsMod(hu * 60, 360) + 360, 360) / 30).floor()] += s * mx;
  }
  // Tri stable (comme Array.prototype.sort) : à égalité, l'indice le plus petit.
  final order = List<int>.generate(12, (i) => i)
    ..sort((p, q) {
      final c = bins[q].compareTo(bins[p]);
      return c != 0 ? c : p.compareTo(q);
    });
  final h1 = bins[order[0]] > 0 ? order[0] * 30 + 15 : 220;
  final h2 = bins[order[1]] > 0 ? order[1] * 30 + 15 : h1 + 40;
  return [
    hsl(h1, 40, 7),
    hsl(h1, 35, 13),
    hsl(h1, 25, 94),
    hsl(h1, 12, 62),
    hsl(h2, 80, 62),
    hsl(h1, 60, 25),
    hsl(h2, 55, 22),
    hsl(h1 + 70, 50, 20),
  ];
}

/// Thème tiré d'une image encodée (JPEG, PNG, WebP…) : réduite en 24×24
/// puis analysée comme dans le tableau de bord.
Future<List<String>> paletteFromImageBytes(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: 24, targetHeight: 24);
  try {
    final frame = await codec.getNextFrame();
    final img = frame.image;
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      if (data == null) throw const FormatException('Image illisible');
      return paletteFromRgba(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    } finally {
      img.dispose();
    }
  } finally {
    codec.dispose();
  }
}
