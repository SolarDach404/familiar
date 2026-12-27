import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:budget/app.dart';
import 'package:budget/core/kv_store.dart';
import 'package:budget/data/category_repository.dart';
import 'package:budget/data/providers.dart';
import 'package:budget/data/repository.dart';

import '../data/test_db.dart';

void main() {
  testWidgets('premier lancement → Commencer → accueil, puis chaque onglet s\'affiche', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = memoryDb();
    addTearDown(() => tester.runAsync(db.close));
    final kv = DbKeyValueStore(Repository(db), {});
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db), keyValueStoreProvider.overrideWithValue(kv)],
      child: const BudgetApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Bienvenue'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Solde actuel'), '1234,56');
    await tester.ensureVisible(find.text('Commencer'));
    await tester.tap(find.text('Commencer'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Bienvenue'), findsNothing);
    expect(kv.get('onboarded'), '1');
    expect(await Repository(db).balances(), {1: 123456});

    for (final tab in ['Opérations', 'Rapports', 'Plus', 'Accueil']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: tab);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('chaque écran secondaire s\'ouvre sans erreur', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = memoryDb();
    addTearDown(() => tester.runAsync(db.close));
    final kv = DbKeyValueStore(Repository(db), {'onboarded': '1'});
    final c = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db), keyValueStoreProvider.overrideWithValue(kv)]);
    addTearDown(c.dispose);
    await tester.runAsync(() => CategoryRepository(db).seedDefaults());
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const BudgetApp()));
    await tester.pump(const Duration(milliseconds: 300));
    const routes = [
      '/add', '/search', '/accounts', '/transfer', '/categories', '/budgets', '/recurring', '/forecast', //
      '/currencies', '/settings/style', '/settings/gallery', '/settings/security', '/sync', '/backup', '/import/mmbackup',
      '/import/csv', '/transactions?category=0',
    ];
    for (final r in routes) {
      c.read(routerProvider).push(r);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull, reason: r);
      c.read(routerProvider).pop();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
