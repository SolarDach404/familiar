import 'package:budget/core/kv_store.dart';
import 'package:budget/features/settings/style_screen.dart';
import 'package:budget/features/settings/theme_gallery_screen.dart';
import 'package:budget/theme/theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(MemoryKeyValueStore kv, Widget home) => ProviderScope(
  overrides: [keyValueStoreProvider.overrideWithValue(kv)],
  child: Consumer(
    builder: (context, ref, _) => MaterialApp(
      theme: ref.watch(familiarThemeDataProvider),
      themeAnimationDuration: ref.watch(themeAnimationDurationProvider),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: true),
        child: FamiliarBackground(child: child!),
      ),
      home: home,
    ),
  ),
);

void main() {
  final ids = [for (final p in kBuiltinPalettes) p.id, 'perso'];
  for (final id in ids) {
    testWidgets('galerie du thème — $id', (tester) async {
      final kv = MemoryKeyValueStore({
        'theme.id': id,
        if (id == 'perso')
          'theme.custom': '["#0b1919","#162d2d","#e8f3f3","#90adad","#674cf0","#1a6666","#241957","#2a1a4d"]',
      });
      await tester.pumpWidget(_app(kv, const ThemeGalleryScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Galerie du thème'), findsOneWidget);
      expect(find.byType(GlassCard), findsWidgets);
      final ext = FamiliarExt.of(tester.element(find.byType(ThemeGalleryScreen)));
      expect(ext.paletteId, id);

      // Défilement complet, puis message et boîte de dialogue.
      await tester.scrollUntilVisible(find.text('Afficher un message'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Afficher un message'));
      await tester.pump();
      expect(find.text('Opération enregistrée.'), findsOneWidget);
      await tester.tap(find.text('Ouvrir une boîte de dialogue'));
      await tester.pumpAndSettle();
      expect(find.text('Supprimer l’opération ?'), findsOneWidget);
      await tester.tap(find.text('Annuler').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('mode éco + gros texte', (tester) async {
    final kv = MemoryKeyValueStore({'theme.id': 'nuit', 'theme.eco': '1'});
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app(kv, const ThemeGalleryScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('écran Style : rendu, thème suivant, surprise, éco', (tester) async {
    final kv = MemoryKeyValueStore();
    await tester.pumpWidget(_app(kv, const StyleScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Plasma'));
    await tester.pumpAndSettle();
    expect(kv.get('theme.look'), 'plasma');
    await tester.ensureVisible(find.text('Thème suivant'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thème suivant'));
    await tester.pumpAndSettle();
    expect(kv.get('theme.id'), 'br-neon');
    await tester.tap(find.text('Surprise me'));
    await tester.pumpAndSettle();
    expect(kv.get('theme.id'), 'perso');
    await tester.scrollUntilVisible(
      find.text('Désactive le flou du verre et l’animation du fond.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Désactive le flou du verre et l’animation du fond.'));
    await tester.pumpAndSettle();
    expect(kv.get('theme.eco'), '1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fond animé : s’anime puis se fige si animations coupées', (tester) async {
    await tester.pumpWidget(
      Theme(
        data: buildFamiliarTheme(nuitPalette),
        child: GlowBackground(bg: nuitPalette.bg, glows: nuitPalette.glows),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(
      Theme(
        data: buildFamiliarTheme(nuitPalette),
        child: GlowBackground(bg: nuitPalette.bg, glows: nuitPalette.glows, animate: false),
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
