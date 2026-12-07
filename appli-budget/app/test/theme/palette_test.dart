import 'package:budget/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Valeurs de style.css (Familiar Perso) : bg bg2 ink mute acc w1 w2 w3, glass.
/// Seule exception : mute de Rose, ajusté pour WCAG AA (#8a6d79 → #866a76).
const Map<String, (List<String>, List<num>, bool)> expected = {
  'calm': (
    ['#0f0f0e', '#1a1a18', '#f5f5f2', '#9b9b93', '#d83c30', '#2b1511', '#1b1b1a', '#3a1a16'],
    [20, 20, 19, .55],
    false,
  ),
  'nuit': (
    ['#0e1118', '#1a2030', '#e8ecf4', '#8590a6', '#5eead4', '#1f4e79', '#5b2a86', '#0f766e'],
    [24, 30, 44, .55],
    false,
  ),
  'papier': (
    ['#efe9dc', '#fbf8f1', '#26231e', '#756e60', '#2848d8', '#f5c9a8', '#c9d7f2', '#e8dcb8'],
    [255, 252, 246, .6],
    true,
  ),
  'braise': (
    ['#160b08', '#2a1510', '#f7e8dc', '#b38b78', '#ff8a3d', '#7a1f12', '#b4491a', '#3b0f2a'],
    [42, 21, 16, .55],
    false,
  ),
  'tty': (
    ['#020a04', '#06150a', '#b7f5c4', '#4f8a5d', '#39ff6a', '#03240e', '#064d1c', '#021a09'],
    [3, 16, 7, .7],
    false,
  ),
  'ocean': (
    ['#06141f', '#0d2a3d', '#e6f4fb', '#7fa6bd', '#35c2d8', '#0b4a6b', '#1a7a8c', '#08243a'],
    [13, 42, 61, .55],
    false,
  ),
  'foret': (
    ['#0a140d', '#15281a', '#e8f3e6', '#86a88a', '#7bd36b', '#1d5a2c', '#3b7f3a', '#0c2a16'],
    [21, 40, 26, .55],
    false,
  ),
  'rose': (
    ['#f6e9ee', '#fff6f8', '#3a2530', '#866a76', '#d6336c', '#f4b6c8', '#d9c2f2', '#f7d9c4'],
    [255, 246, 248, .6],
    true,
  ),
  'contraste': (
    ['#000000', '#101010', '#ffffff', '#e0e0e0', '#ffe600', '#000000', '#000000', '#000000'],
    [0, 0, 0, .92],
    false,
  ),
};

void main() {
  test('16 thèmes intégrés : 7 Briefing (Champagne par défaut) puis les 9 Familiar', () {
    expect(kBuiltinPalettes.take(7).map((p) => p.id), [
      'br-champagne',
      'br-neon',
      'br-emeraude',
      'br-braise',
      'br-ocean',
      'br-amethyste',
      'br-argent',
    ]);
    expect(kDefaultThemeId, 'br-champagne');
    expect(kFamiliarPalettes.map((p) => p.id), [
      'calm',
      'nuit',
      'papier',
      'braise',
      'tty',
      'ocean',
      'foret',
      'rose',
      'contraste',
    ]);
    expect(kFamiliarPalettes.map((p) => p.label), [
      'Calm',
      'Nuit',
      'Papier',
      'Braise',
      'TTY',
      'Océan',
      'Forêt',
      'Rose',
      'Contraste',
    ]);
  });

  for (final MapEntry(key: id, value: (hexes, glass, light)) in expected.entries) {
    test('palette $id = style.css', () {
      final p = builtinPalette(id)!;
      expect(p.hexes, hexes);
      expect(p.isLight, light);
      expect(p.glass.a, closeTo(glass[3].toDouble(), 1e-6));
      expect(
        hexFromColor(p.glass),
        hexFromColor(Color.fromARGB(255, glass[0].toInt(), glass[1].toInt(), glass[2].toInt())),
      );
    });
  }

  test('particularités : TTY mono, Calm verre 24/1.8, Contraste bordure blanche 2 px', () {
    expect(ttyPalette.mono, isTrue);
    expect(kBuiltinPalettes.where((p) => p.mono).map((p) => p.id), ['tty']);
    expect(calmPalette.glassBlur, 24);
    expect(calmPalette.glassSaturation, 1.8);
    expect(nuitPalette.glassBlur, 18);
    expect(nuitPalette.glassSaturation, 1.3);
    expect(contrastePalette.cardBorderWidth, 2);
    expect(contrastePalette.cardBorderColor, const Color(0xFFFFFFFF));
  });

  test('Perso : verre = bg2 à 60 %, clair/sombre selon lum()', () {
    final dark = FamiliarPalette.custom(nuitPalette.hexes);
    expect(dark.id, 'perso');
    expect(dark.isLight, isFalse);
    expect(dark.glass.a, closeTo(.6, 1e-6));
    expect(hexFromColor(dark.glass), '#1a2030');
    expect(FamiliarPalette.custom(papierPalette.hexes).isLight, isTrue);
  });

  test('ThemeData : primary = acc, surface = bg2, onSurface = ink, onSurfaceVariant = mute', () {
    for (final p in kBuiltinPalettes) {
      final t = buildFamiliarTheme(p);
      expect(t.useMaterial3, isTrue);
      expect(t.colorScheme.primary, p.acc);
      expect(t.colorScheme.surface, p.bg2);
      expect(t.colorScheme.onSurface, p.ink);
      expect(t.colorScheme.onSurfaceVariant, p.mute);
      expect(t.colorScheme.brightness == Brightness.light, p.isLight);
      expect(t.scaffoldBackgroundColor.a, 0);
      final ext = t.extension<FamiliarExt>()!;
      expect(ext.glass, p.glass);
      expect(ext.mono, p.mono);
      expect(ext.glows, [p.w1, p.w2, p.w3]);
    }
    expect(buildFamiliarTheme(ttyPalette).textTheme.bodyMedium!.fontFamily, FamiliarTokens.monoFamily);
    final ext = buildFamiliarTheme(nuitPalette).extension<FamiliarExt>()!;
    expect(ext.border, nuitPalette.ink.withValues(alpha: .12));
    expect(ext.money().fontFeatures, contains(const FontFeature.tabularFigures()));
  });
}
