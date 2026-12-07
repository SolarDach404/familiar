import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:budget/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// Random déterministe : renvoie les valeurs données, dans l'ordre.
class _SeqRandom implements math.Random {
  _SeqRandom(this.values);
  final List<double> values;
  var _i = 0;
  @override
  double nextDouble() => values[_i++ % values.length];
  @override
  int nextInt(int max) => (nextDouble() * max).floor();
  @override
  bool nextBool() => nextDouble() < .5;
}

final _hex = RegExp(r'^#[0-9a-f]{6}$');

Uint8List _pixels(List<int> Function(int i) f) {
  final d = Uint8List(24 * 24 * 4);
  for (var i = 0; i < 576; i++) {
    d.setAll(i * 4, [...f(i), 255]);
  }
  return d;
}

void main() {
  group('hsl() = app.js', () {
    test('valeurs de référence', () {
      expect(hsl(0, 100, 50), '#ff0000');
      expect(hsl(120, 100, 25), '#008000');
      // Calcul à la main : l = .07, q = .4·.07 = .028 ; h/30 = 7
      // f(0): k = 7 → min(4, 2, 1) = 1 → .07 − .028 = .042 → 10.71 → 11 = 0b
      // f(8): k = 3 → min(0, 6, 1) = 0 → .07 → 17.85 → 18 = 12
      // f(4): k = 11 → min(8, −2, 1) = −2 → max(−1) → .098 → 24.99 → 25 = 19
      expect(hsl(210, 40, 7), '#0b1219');
    });
    test('teintes hors plage et décimales (vérifiées avec node)', () {
      expect(hsl(-30, 85, 62), '#f04c9e');
      expect(hsl(400.5, 55, 22), '#574319');
      expect(hsl(359.9, 100, 50), '#ff0000');
    });
  });

  group('codes FD-', () {
    const nuit = ['#0e1118', '#1a2030', '#e8ecf4', '#8590a6', '#5eead4', '#1f4e79', '#5b2a86', '#0f766e'];
    // Produit par `"FD-" + btoa(JSON.stringify([...]))` dans node.
    const nuitCode =
        'FD-WyIjMGUxMTE4IiwiIzFhMjAzMCIsIiNlOGVjZjQiLCIjODU5MGE2IiwiIzVlZWFkNCIsIiMxZjRlNzkiLCIjNWIyYTg2IiwiIzBmNzY2ZSJd';

    test('export identique au tableau de bord', () {
      expect(exportThemeCode(nuit), nuitCode);
      expect(exportThemeCode(nuit), 'FD-${base64Encode(utf8.encode(jsonEncode(nuit)))}');
      expect(exportThemeCode(nuitPalette.hexes), nuitCode);
    });

    test('import : avec/sans préfixe, espaces, majuscules, aller-retour', () {
      expect(importThemeCode(nuitCode), nuit);
      expect(importThemeCode('  ${nuitCode.substring(3)}\n'), nuit);
      final upper = nuit.map((h) => h.toUpperCase()).toList();
      expect(importThemeCode(exportThemeCode(upper)), upper);
      for (final p in kBuiltinPalettes) {
        expect(importThemeCode(exportThemeCode(p.hexes)), p.hexes);
      }
      // Sans « = » final (atob l'accepte).
      final unpadded = exportThemeCode(calmPalette.hexes).replaceAll('=', '');
      expect(importThemeCode(unpadded), calmPalette.hexes);
    });

    test('import refuse les codes invalides', () {
      String enc(Object v) => 'FD-${base64Encode(utf8.encode(jsonEncode(v)))}';
      expect(importThemeCode(''), isNull);
      expect(importThemeCode('FD-'), isNull);
      expect(importThemeCode('FD-pas du base64 !'), isNull);
      expect(importThemeCode(enc(nuit.sublist(0, 7))), isNull);
      expect(importThemeCode(enc([...nuit, '#000000'])), isNull);
      expect(importThemeCode(enc([...nuit.sublist(0, 7), '#12345'])), isNull);
      expect(importThemeCode(enc([...nuit.sublist(0, 7), 'red'])), isNull);
      expect(importThemeCode(enc([...nuit.sublist(0, 7), '#gggggg'])), isNull);
      expect(importThemeCode(enc({'bg': '#000000'})), isNull);
      expect(importThemeCode(enc([...nuit.sublist(0, 7), 42])), isNull);
      expect(importThemeCode(base64Encode(utf8.encode('{oops'))), isNull);
    });
  });

  group('surprise()', () {
    test('déterministe et identique à app.js (node) pour un tirage donné', () {
      expect(surpriseColors(_SeqRandom([.5, .25])), [
        '#0b1919',
        '#162d2d',
        '#e8f3f3',
        '#90adad',
        '#674cf0',
        '#1a6666',
        '#241957',
        '#2a1a4d',
      ]);
      expect(surpriseColors(_SeqRandom([.123, .987])), [
        '#19150b',
        '#2d2716',
        '#f3f0e8',
        '#ada590',
        '#4cb2f0',
        '#66521a',
        '#194057',
        '#1a4d1d',
      ]);
    });

    test('Random à graine : reproductible, 8 couleurs hexadécimales valides', () {
      for (var seed = 0; seed < 200; seed++) {
        final a = surpriseColors(math.Random(seed));
        expect(a, surpriseColors(math.Random(seed)));
        expect(a, hasLength(8));
        expect(a.every(_hex.hasMatch), isTrue, reason: '$a');
      }
    });
  });

  group('thème tiré d’une image (port de themeFromWallpaper)', () {
    test('rouge dominant puis bleu', () {
      final d = _pixels((i) => i < 288 ? [255, 0, 0] : (i < 432 ? [0, 0, 255] : [128, 128, 128]));
      expect(paletteFromRgba(d), [
        '#190e0b',
        '#2d1b16',
        '#f4eeec',
        '#aa9892',
        '#7751ec',
        '#662d1a',
        '#291957',
        '#374d1a',
      ]);
    });
    test('teinte négative (rose) puis vert', () {
      final d = _pixels((i) => i < 300 ? [255, 0, 128] : [40, 200, 90]);
      expect(paletteFromRgba(d), [
        '#190b15',
        '#2d1627',
        '#f4ecf2',
        '#aa92a4',
        '#51ec77',
        '#661a53',
        '#195729',
        '#4d2f1a',
      ]);
    });
    test('image grise : teinte 220 par défaut', () {
      final d = _pixels((i) => [128, 128, 128]);
      expect(paletteFromRgba(d), [
        '#0b0f19',
        '#161d2d',
        '#eceef4',
        '#929aaa',
        '#8451ec',
        '#1a3366',
        '#2e1957',
        '#441a4d',
      ]);
    });
  });
}
