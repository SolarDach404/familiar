import 'dart:convert';
import 'dart:math' as math;

import 'package:budget/core/kv_store.dart';
import 'package:budget/theme/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late MemoryKeyValueStore kv;
  late DateTime now;
  ProviderContainer make() {
    final c = ProviderContainer(
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        themeClockProvider.overrideWithValue(() => now),
        themeRandomProvider.overrideWithValue(math.Random(7)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    kv = MemoryKeyValueStore();
    now = DateTime(2026, 12, 7, 12);
  });

  test('par défaut : Briefing Champagne Nocturne, fond aurora, voile 25', () {
    final c = make();
    final s = c.read(themeControllerProvider);
    expect(s.themeId, 'br-champagne');
    expect(s.look, BriefingLook.nocturne);
    expect(s.veil, 25);
    expect(s.eco, isFalse);
    expect(s.effectiveWallpaper, isNull);
    expect(c.read(familiarPaletteProvider), briefingPalette(BriefingAccent.champagne));
    // Calm garde son fond « vagues noires ».
    c.read(themeControllerProvider.notifier).setTheme('calm');
    expect(c.read(themeControllerProvider).effectiveWallpaper!.asset, 'assets/wallpapers/vagues-noires.jpg');
    expect(c.read(familiarPaletteProvider), calmPalette);
  });

  test('style Briefing : persiste, garde l’accent, ramène à Briefing depuis un thème Familiar', () {
    final c = make();
    final ctrl = c.read(themeControllerProvider.notifier);
    ctrl.setTheme('br-neon');
    ctrl.setLook(BriefingLook.plasma);
    expect(c.read(themeControllerProvider).themeId, 'br-neon');
    expect(
      c.read(familiarPaletteProvider).briefing,
      const BriefingStyle(accent: BriefingAccent.neon, look: BriefingLook.plasma),
    );
    expect(kv.get('theme.look'), 'plasma');
    ctrl.setTheme('nuit');
    ctrl.setLook(BriefingLook.porcelaine);
    expect(c.read(themeControllerProvider).themeId, 'br-champagne');
    expect(c.read(familiarPaletteProvider).isLight, isTrue);
    final c2 = make();
    expect(c2.read(themeControllerProvider).look, BriefingLook.porcelaine);
  });

  test('setTheme persiste ; fond animé hors Calm ; « aucun fond » respecté', () {
    final c = make();
    final ctrl = c.read(themeControllerProvider.notifier);
    ctrl.setTheme('nuit');
    expect(kv.get('theme.id'), 'nuit');
    expect(c.read(themeControllerProvider).effectiveWallpaper, isNull);
    ctrl.setTheme('inconnu');
    expect(c.read(themeControllerProvider).themeId, 'nuit');
    ctrl.setTheme('perso'); // pas encore défini
    expect(c.read(themeControllerProvider).themeId, 'nuit');
    ctrl.setTheme('calm');
    ctrl.setWallpaper(kNoWallpaper);
    expect(c.read(themeControllerProvider).effectiveWallpaper, isNull);
    ctrl.setWallpaper('b2');
    expect(c.read(themeControllerProvider).effectiveWallpaper!.asset, 'assets/wallpapers/topographie.jpg');
    // Relecture depuis le stockage.
    final c2 = make();
    expect(c2.read(themeControllerProvider).themeId, 'calm');
    expect(c2.read(themeControllerProvider).wallpaperId, 'b2');
  });

  test('nextTheme parcourt la liste, Perso compris s’il existe', () {
    final c = make();
    final ctrl = c.read(themeControllerProvider.notifier);
    final seen = <String>[];
    for (var i = 0; i < 16; i++) {
      ctrl.nextTheme();
      seen.add(c.read(themeControllerProvider).themeId);
    }
    expect(seen, [
      'br-neon',
      'br-emeraude',
      'br-braise',
      'br-ocean',
      'br-amethyste',
      'br-argent', //
      'calm',
      'nuit',
      'papier',
      'braise',
      'tty',
      'ocean',
      'foret',
      'rose',
      'contraste',
      'br-champagne',
    ]);
    ctrl.setCustom(nuitPalette.hexes);
    expect(c.read(themeControllerProvider).themeId, 'perso');
    ctrl.nextTheme();
    expect(c.read(themeControllerProvider).themeId, 'br-champagne');
    ctrl.setTheme('contraste');
    ctrl.nextTheme();
    expect(c.read(themeControllerProvider).themeId, 'perso');
  });

  test('Perso, surprise, export / import', () {
    final c = make();
    final ctrl = c.read(themeControllerProvider.notifier);
    ctrl.surprise();
    final s = c.read(themeControllerProvider);
    expect(s.themeId, 'perso');
    expect(s.custom, surpriseColors(math.Random(7)));
    expect(jsonDecode(kv.get('theme.custom')!), s.custom);
    final code = ctrl.exportCode();
    ctrl.setCustom(rosePalette.hexes);
    expect(ctrl.importCode(code), isTrue);
    expect(c.read(themeControllerProvider).custom, s.custom);
    expect(ctrl.importCode('FD-n’importe quoi'), isFalse);
    expect(c.read(themeControllerProvider).custom, s.custom);
    ctrl.setCustomColor(4, '#ff0000');
    expect(c.read(themeControllerProvider).custom![4], '#ff0000');
    expect(c.read(familiarPaletteProvider).acc, const Color(0xFFFF0000));
    expect(() => ctrl.setCustom(['#000000']), throwsArgumentError);
  });

  test('voile, éco, thème automatique', () {
    final c = make();
    final ctrl = c.read(themeControllerProvider.notifier);
    ctrl.setVeil(140);
    expect(c.read(themeControllerProvider).veil, 100);
    ctrl.setEco(true);
    expect(c.read(familiarThemeDataProvider).extension<FamiliarExt>()!.eco, isTrue);
    ctrl.setAutoTheme(const AutoThemeConfig(on: true, fade: 2));
    // 12 h → plage 07:00 = papier, appliquée avec le fondu réglé.
    expect(c.read(themeControllerProvider).themeId, 'papier');
    expect(c.read(themeAnimationDurationProvider), const Duration(seconds: 2));
    // Choix manuel : gardé jusqu'à la plage suivante.
    ctrl.setTheme('nuit');
    expect(c.read(themeAnimationDurationProvider), FamiliarTokens.themeChange);
    ctrl.runAuto();
    expect(c.read(themeControllerProvider).themeId, 'nuit');
    now = DateTime(2026, 12, 7, 18, 1);
    ctrl.runAuto();
    expect(c.read(themeControllerProvider).themeId, 'braise');
    now = DateTime(2026, 12, 8, 2);
    ctrl.runAuto();
    expect(c.read(themeControllerProvider).themeId, 'tty');
    // Au redémarrage, la plage en cours s'applique directement.
    now = DateTime(2026, 12, 8, 8);
    expect(make().read(themeControllerProvider).themeId, 'papier');
  });
}
