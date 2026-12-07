import 'dart:convert';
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

  group('thèmes Familiar', () {
    for (final f in FamiliarTheme.values) {
      test('contraste ${f.label}', () {
        final s = BriefingStyle.familiar(f.palette);
        final p = f.palette;
        // Exigences du cahier des charges : ink/bg, mute/bg2, acc/bg.
        expect(contrastRatio(p.ink, p.bg), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(p.mute, p.bg2), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(s.accent, s.bg), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(s.ink, s.cardSurface), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(s.onAccent, s.accent), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(s.danger, s.cardSurface), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(s.ok, s.cardSurface), greaterThanOrEqualTo(3.0));
        for (final c in categoryPalette) {
          expect(contrastRatio(s.readable(c), s.bg), greaterThanOrEqualTo(3.0));
        }
      });
    }

    test('Contraste passe AA partout', () {
      final p = FamiliarTheme.contraste.palette;
      expect(contrastRatio(p.mute, p.bg2), greaterThanOrEqualTo(4.5));
      expect(contrastRatio(p.acc, p.bg), greaterThanOrEqualTo(4.5));
    });

    test('code FD- identique au dashboard (btoa du JSON)', () {
      // Code produit par shareTheme() du dashboard pour Nuit :
      // "FD-" + btoa(JSON.stringify([...8 couleurs]))
      const js = '["#0e1118","#1a2030","#e8ecf4","#8590a6","#5eead4","#1f4e79","#5b2a86","#0f766e"]';
      final fromJs = 'FD-${base64.encode(utf8.encode(js))}';
      expect(FamiliarCode.encode(FamiliarTheme.nuit.palette), fromJs);
      expect(FamiliarCode.decode(fromJs), FamiliarTheme.nuit.palette);
      expect(FamiliarCode.decode('FD-xxx'), isNull);
      expect(FamiliarCode.decode('BR-abc'), isNull);
    });

    test('hsl() identique à celui du dashboard', () {
      // Valeurs calculées avec hsl() de app.js.
      expect(colorToHex(jsHsl(0, 100, 50)), '#FF0000');
      expect(colorToHex(jsHsl(210, 40, 7)), '#0B1219');
      expect(colorToHex(jsHsl(-30, 85, 62)), '#F04C9E');
    });

    test('Surprise me : 8 couleurs, texte lisible', () {
      final r = Random(3);
      for (var i = 0; i < 30; i++) {
        final p = familiarSurprise(r);
        expect(contrastRatio(p.ink, p.bg), greaterThanOrEqualTo(4.5));
      }
    });

    test('réglages Familiar : JSON aller-retour et style', () {
      final custom = familiarSurprise(Random(9));
      final t = ThemeSettings(familiar: 'perso', familiarCustom: custom, wallpaper: Wallpaper.topographie, veil: 40);
      final back = ThemeSettings.fromJson(jsonDecode(jsonEncode(t.toJson())) as Map<String, Object?>);
      expect(back, t);
      final st = back.styleAt(DateTime(2026), Brightness.dark);
      expect(st.isFamiliar, isTrue);
      expect(st.wallpaper, Wallpaper.topographie.asset);
      expect(st.veil, closeTo(0.4, 1e-9));
      // Calm : fond « vagues noires » par défaut.
      const calm = ThemeSettings(familiar: 'calm');
      expect(calm.effectiveWallpaper, Wallpaper.vagues);
      // Thème suivant reste dans Familiar.
      expect(calm.next().familiar, 'nuit');
      // Retour à Briefing.
      expect(calm.copyWith(briefing: true).familiarPalette, isNull);
    });

    test('buildTheme : police mono pour TTY', () {
      final th = buildTheme(BriefingStyle.familiar(FamiliarTheme.tty.palette));
      expect(th.textTheme.bodyMedium!.fontFamily, 'monospace');
    });
  });
}
