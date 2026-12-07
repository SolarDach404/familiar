import 'dart:math';

import 'package:budget/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Seuils WCAG 2.x retenus :
/// - ink/bg et mute/bg2 ≥ 4,5 : texte courant, niveau AA (critère 1.4.3) ;
/// - acc/bg ≥ 3,0 : l'accent sert aux composants d'interface (boutons,
///   curseurs, interrupteurs, contours de focus) et au texte en gros
///   caractères ; c'est le seuil AA « non-text contrast » (1.4.11) et
///   « large text » (1.4.3). Le texte courant en couleur d'accent passe par
///   `readableOn(…, min: 4.5)` (voir `secondary` / boutons texte).
void main() {
  test('luminance et contraste WCAG de référence', () {
    expect(relativeLuminance(const Color(0xFF000000)), 0);
    expect(relativeLuminance(const Color(0xFFFFFFFF)), closeTo(1, 1e-9));
    expect(contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 1e-9));
    expect(contrastRatio(const Color(0xFF777777), const Color(0xFFFFFFFF)), closeTo(4.48, .01));
    expect(contrastRatio(const Color(0xFF123456), const Color(0xFF123456)), closeTo(1, 1e-9));
  });

  for (final p in kBuiltinPalettes) {
    test('contraste AA — ${p.label}', () {
      expect(contrastRatio(p.ink, p.bg), greaterThanOrEqualTo(4.5), reason: 'ink/bg');
      expect(contrastRatio(p.mute, p.bg2), greaterThanOrEqualTo(4.5), reason: 'mute/bg2');
      expect(contrastRatio(p.acc, p.bg), greaterThanOrEqualTo(3.0), reason: 'acc/bg');
    });
  }

  test('readableOn atteint la cible et garde la teinte', () {
    const bgs = [Color(0xFF000000), Color(0xFFFFFFFF), Color(0xFF0F0F0E), Color(0xFFEFE9DC), Color(0xFF777777)];
    const colors = [Color(0xFF1F4E79), Color(0xFFFFE600), Color(0xFF5B2A86), Color(0xFFD83C30), Color(0xFF808080)];
    for (final bg in bgs) {
      for (final c in colors) {
        for (final min in [3.0, 4.5]) {
          final r = readableOn(c, bg, min: min);
          expect(contrastRatio(r, bg), greaterThanOrEqualTo(min), reason: '$c sur $bg');
        }
      }
    }
    // Déjà lisible : inchangée.
    expect(readableOn(const Color(0xFFFFFFFF), const Color(0xFF000000)), const Color(0xFFFFFFFF));
    // Teinte conservée.
    final r = readableOn(const Color(0xFF1F4E79), const Color(0xFF0E1118), min: 4.5);
    expect(HSLColor.fromColor(r).hue, closeTo(HSLColor.fromColor(const Color(0xFF1F4E79)).hue, 2));
  });

  test('chartPalette : 12 couleurs distinctes lisibles sur bg et bg2', () {
    for (final p in [...kBuiltinPalettes, FamiliarPalette.custom(surpriseColors(_FixedRandom()))]) {
      final cs = chartPalette(p);
      expect(cs, hasLength(12));
      expect(cs.toSet(), hasLength(12), reason: p.id);
      for (final c in cs) {
        expect(contrastRatio(c, p.bg), greaterThanOrEqualTo(3.0), reason: '${p.id} $c');
        expect(contrastRatio(c, p.bg2), greaterThanOrEqualTo(3.0), reason: '${p.id} $c');
      }
    }
  });

  test('montants positifs/négatifs lisibles (≥ 4,5) sur chaque thème', () {
    for (final p in kBuiltinPalettes) {
      final ext = buildFamiliarTheme(p).extension<FamiliarExt>()!;
      expect(contrastRatio(ext.positive, p.bg2), greaterThanOrEqualTo(4.5), reason: p.id);
      expect(contrastRatio(ext.negative, p.bg2), greaterThanOrEqualTo(4.5), reason: p.id);
    }
  });
}

class _FixedRandom implements Random {
  @override
  double nextDouble() => .42;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}
