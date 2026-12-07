import 'package:budget/core/kv_store.dart';
import 'package:budget/features/settings/theme_gallery_screen.dart';
import 'package:budget/theme/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('valeurs reprises de Briefing', () {
    expect(BriefingAccent.values.map((a) => a.label), [
      'Champagne',
      'Néon',
      'Émeraude',
      'Braise',
      'Océan',
      'Améthyste',
      'Argent',
    ]);
    expect(BriefingAccent.champagne.primary, const Color(0xFFE9C98B));
    expect(BriefingAccent.champagne.plasma1, const Color(0xFF9D7CFF));
    expect(BriefingAccent.champagne.plasma2, const Color(0xFF5CE1E6));
    expect(BriefingLook.values.map((l) => l.label), [
      'Nocturne',
      'Plasma',
      'Verre liquide',
      'Neumorphisme',
      'Porcelaine',
    ]);
    expect(BriefingLook.nocturne.bg, const Color(0xFF07080D));
    expect((BriefingLook.plasma.aurora, BriefingLook.plasma.glass, BriefingLook.plasma.halo), (1.8, 0.8, 1.6));
    final p = briefingPalette(BriefingAccent.champagne);
    expect(p.ink, const Color(0xFFEEF0F7));
    expect(p.mute, const Color(0xFF8E95AB));
    expect(p.acc, const Color(0xFFE9C98B));
    final ext = buildFamiliarTheme(p).extension<FamiliarExt>()!;
    expect(ext.cardRadius, 24);
    expect(ext.positive, const Color(0xFF7CE0B0));
    expect(ext.negative, const Color(0xFFFF7A93));
  });

  for (final look in BriefingLook.values) {
    for (final a in BriefingAccent.values) {
      test('contraste AA — Briefing ${a.label} ${look.label}', () {
        final p = briefingPalette(a, look);
        expect(contrastRatio(p.ink, p.bg), greaterThanOrEqualTo(4.5), reason: 'ink/bg');
        expect(contrastRatio(p.ink, p.bg2), greaterThanOrEqualTo(4.5), reason: 'ink/bg2');
        expect(contrastRatio(p.mute, p.bg2), greaterThanOrEqualTo(4.5), reason: 'mute/bg2');
        expect(contrastRatio(p.acc, p.bg), greaterThanOrEqualTo(3.0), reason: 'acc/bg');
        final ext = buildFamiliarTheme(p).extension<FamiliarExt>()!;
        expect(contrastRatio(ext.positive, p.bg2), greaterThanOrEqualTo(4.5));
        expect(contrastRatio(ext.negative, p.bg2), greaterThanOrEqualTo(4.5));
        final cs = chartPalette(p);
        expect(cs.toSet(), hasLength(12));
        for (final c in cs) {
          expect(contrastRatio(c, p.bg), greaterThanOrEqualTo(3.0), reason: '$c');
        }
      });
    }
  }

  for (final look in BriefingLook.values) {
    testWidgets('galerie — style ${look.label}', (tester) async {
      final kv = MemoryKeyValueStore({'theme.id': 'br-ocean', 'theme.look': look.name});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [keyValueStoreProvider.overrideWithValue(kv)],
          child: Consumer(
            builder: (context, ref, _) => MaterialApp(
              theme: ref.watch(familiarThemeDataProvider),
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c).copyWith(disableAnimations: true),
                child: FamiliarBackground(child: child!),
              ),
              home: const ThemeGalleryScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final ext = FamiliarExt.of(tester.element(find.byType(ThemeGalleryScreen)));
      expect(ext.briefing, BriefingStyle(accent: BriefingAccent.ocean, look: look));
      expect(find.byType(BackdropFilter), look.flat ? findsNothing : findsWidgets);
    });
  }
}
