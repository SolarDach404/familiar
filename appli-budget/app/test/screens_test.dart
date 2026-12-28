import 'dart:io';

import 'package:budget/app.dart';
import 'package:budget/data/db.dart';
import 'package:budget/data/demo.dart';
import 'package:budget/data/repo.dart';
import 'package:budget/features/sync/second_brain.dart';
import 'package:budget/features/transfers/transfer_screen.dart';
import 'package:budget/providers.dart';
import 'package:budget/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/db.dart';

/// Chaque écran s'ouvre à la taille d'un téléphone, avec des données inventées.
void main() {
  late AppDatabase db;
  late GoRouter router;

  // La police de test, très large, ferait déborder des textes qui tiennent sur un vrai téléphone.
  setUpAll(() async {
    final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto');
    for (final w in ['Regular', 'Medium', 'Bold']) {
      final f = File('$dir/Roboto-$w.ttf');
      if (f.existsSync()) roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await roboto.load();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> open(WidgetTester tester, String route) async {
    Intl.defaultLocale = 'fr';
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await initializeDateFormatting('fr');
      db = memoryDb();
      await seedDemo(db);
    });
    final prefs = await SharedPreferences.getInstance();
    router = buildRouter(initialLocation: route);
    await tester.pumpWidget(ProviderScope(overrides: [
      databaseProvider.overrideWithValue(db),
      prefsProvider.overrideWithValue(prefs),
      syncAvailableProvider.overrideWithValue(false),
    ], child: BudgetApp(router: router)));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  }

  for (final route in [
    '/', '/ops', '/reports', '/budgets', '/more', '/add', '/transfer', '/accounts', '/categories',
    '/recurring', '/currencies', '/backup', '/settings/theme', '/settings/gallery', '/import', '/import-csv',
    '/search', '/sync', '/welcome',
  ]) {
    testWidgets('écran $route', (tester) async {
      await open(tester, route);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Page Not Found'), findsNothing);
      await close(tester);
    });
  }

  testWidgets('un virement est dans les opérations, s\'ouvre, et un double appui n\'en crée pas deux', (tester) async {
    await open(tester, '/more');
    late int before;
    await tester.runAsync(() async {
      final accs = await Repo(db).accounts();
      await db.into(db.transfers).insert(TransfersCompanion.insert(
          fromAccountId: accs[0].id, toAccountId: accs[1].id, fromAmount: 123456, toAmount: 123456,
          fromCurrency: accs[0].currency, toCurrency: accs[0].currency, date: DateTime.now()));
      before = (await Repo(db).transfers()).length;
    });
    router.go('/ops');
    await settle(tester);
    expect(find.byType(TransferTile), findsWidgets);
    await tester.tap(find.byType(TransferTile).first);
    await settle(tester);
    expect(find.text('Modifier le virement'), findsOneWidget);
    final save = find.text('Enregistrer le virement');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.tap(save, warnIfMissed: false);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(TransferScreen), findsNothing);
    late int after;
    await tester.runAsync(() async => after = (await Repo(db).transfers()).length);
    expect(after, before);
    await close(tester);
  });

  testWidgets('double appui sur ✓ : une seule dépense', (tester) async {
    await open(tester, '/ops');
    Future<int> count() async => (await tester.runAsync(() => Repo(db).transactions()))!.length;
    final before = await count();
    router.push('/add');
    await settle(tester);
    await tester.tap(find.text('7').last);
    await tester.pump();
    final ok = find.byIcon(Icons.check_rounded).last;
    await tester.tap(ok);
    await tester.tap(ok, warnIfMissed: false);
    await settle(tester);
    expect(await count(), before + 1);
    await close(tester);
  });

  testWidgets('voir un compte depuis la liste des comptes, puis revenir', (tester) async {
    await open(tester, '/');
    router.push('/accounts');
    await settle(tester);
    final name = (await tester.runAsync(() => Repo(db).accounts()))!.first.name;
    await tester.tap(find.text(name).last);
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Opérations'), findsWidgets);
    expect(find.byType(TxDayList), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text(name), findsWidgets);
    await close(tester);
  });

  testWidgets('depuis l\'accueil : un compte, une catégorie, puis « Tout voir »', (tester) async {
    await open(tester, '/');
    for (final route in ['/list?account=1', '/list?from=2026-01-01&to=2026-12-31&cat=none']) {
      router.push(route);
      await settle(tester);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await settle(tester);
    }
    router.go('/ops');
    await settle(tester);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
