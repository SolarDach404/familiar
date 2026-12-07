import 'dart:math';

import 'package:budget/core/color_utils.dart';
import 'package:budget/theme/briefing_theme.dart';
import 'package:budget/theme/theme_settings.dart';
import 'package:budget/theme/tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('contraste WCAG pour chaque style × accent', () {
    for (final look in Look.values) {
      for (final accent in Accent.values) {
        test('${look.label} / ${accent.label}', () {
          final s = BriefingStyle.resolve(look, AccentColors.of(accent));
          // Texte principal : AA (4,5:1) sur le fond et sur une carte.
          expect(contrastRatio(s.ink, s.bg), greaterThanOrEqualTo(4.5));
          expect(contrastRatio(s.ink, s.cardSurface), greaterThanOrEqualTo(4.5));
          // Texte secondaire : AA sur une carte.
          expect(contrastRatio(s.mute, s.cardSurface), greaterThanOrEqualTo(4.5));
          // Accent (icônes, graphiques) : 3:1 sur le fond.
          expect(contrastRatio(s.accent, s.bg), greaterThanOrEqualTo(3.0));
          // Texte sur un bouton accent : AA.
          expect(contrastRatio(s.onAccent, s.accent), greaterThanOrEqualTo(4.5));
          // Rouge / vert des montants : 3:1 (gros chiffres).
          expect(contrastRatio(s.danger, s.cardSurface), greaterThanOrEqualTo(3.0));
          expect(contrastRatio(s.ok, s.cardSurface), greaterThanOrEqualTo(3.0));
        });
      }
    }
  });

  test('palette des catégories lisible sur chaque fond', () {
    for (final look in Look.values) {
      final s = BriefingStyle.resolve(look, AccentColors.of(Accent.champagne));
      for (final c in categoryPalette) {
        expect(contrastRatio(s.readable(c), s.bg), greaterThanOrEqualTo(3.0));
      }
    }
  });

  test('code de thème : aller-retour', () {
    final c = AccentColors.of(Accent.neon);
    final code = ThemeCode.encode(Look.plasma, c);
    expect(code, startsWith('BR-'));
    final back = ThemeCode.decode(code)!;
    expect(back.$1, Look.plasma);
    expect(back.$2, c);
    expect(ThemeCode.decode('FD-abc'), isNull);
    expect(ThemeCode.decode('BR-!!!'), isNull);
  });

  test('« Surprends-moi » donne un accent lisible', () {
    final r = Random(1);
    for (var i = 0; i < 50; i++) {
      final s = BriefingStyle.resolve(Look.nocturne, surprise(r));
      expect(contrastRatio(s.accent, s.bg), greaterThanOrEqualTo(3.0));
    }
  });

  test('réglages : JSON aller-retour', () {
    const t = ThemeSettings(look: Look.verre, accent: Accent.ocean, autoByHour: true);
    final back = ThemeSettings.fromJson(t.toJson());
    expect(back.look, Look.verre);
    expect(back.accent, Accent.ocean);
    expect(back.autoByHour, isTrue);
  });

  test('buildTheme fonctionne pour chaque style', () {
    for (final look in Look.values) {
      final th = buildTheme(BriefingStyle.resolve(look, AccentColors.of(Accent.braise)));
      expect(th.extension<BriefingStyle>(), isNotNull);
      expect(th.brightness, look.isDark ? Brightness.dark : Brightness.light);
    }
  });
}
