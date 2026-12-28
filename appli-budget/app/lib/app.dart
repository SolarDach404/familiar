import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/period.dart';
import 'core/upkeep.dart';
import 'data/db.dart';
import 'features/accounts/accounts_screen.dart';
import 'features/backup/backup_screen.dart';
import 'features/budgets/budgets_screen.dart';
import 'features/categories/categories_screen.dart';
import 'features/currencies/currencies_screen.dart';
import 'features/dashboard/home_screen.dart';
import 'features/import_csv/csv_import_screen.dart';
import 'features/import_legacy/import_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/recurring/recurring_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/security/lock.dart';
import 'features/settings/gallery_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/theme_screen.dart';
import 'features/sync/sync_screen.dart';
import 'features/transactions/quick_add_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'features/transfers/transfer_screen.dart';
import 'providers.dart';
import 'theme/briefing_theme.dart';

GoRouter buildRouter({String initialLocation = '/'}) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => _Shell(shell: shell),
          branches: [
            StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/ops',
                builder: (_, st) => TransactionsScreen(key: ValueKey(st.uri.toString()), initial: _filterFrom(st.uri.queryParameters)),
              ),
            ]),
            StatefulShellBranch(routes: [GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen())]),
            StatefulShellBranch(routes: [GoRoute(path: '/more', builder: (_, _) => const SettingsScreen())]),
          ],
        ),
        GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
        GoRoute(path: '/add', builder: (_, st) => QuickAddScreen(
            initialType: st.uri.queryParameters['type'] == 'income' ? TxType.income : TxType.expense)),
        GoRoute(path: '/edit/:id', builder: (_, st) => QuickAddScreen(txId: int.tryParse(st.pathParameters['id']!))),
        GoRoute(path: '/search', builder: (_, _) => const TransactionsScreen(searchMode: true)),
        // Même écran que l'onglet Opérations, ouvert par-dessus avec un filtre : pousser l'onglet
        // lui-même (`/ops`) plante, car il existe déjà dans la barre du bas.
        GoRoute(path: '/list', builder: (_, st) => TransactionsScreen(initial: _filterFrom(st.uri.queryParameters))),
        GoRoute(path: '/accounts', builder: (_, _) => const AccountsScreen()),
        GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen()),
        GoRoute(path: '/budgets', builder: (_, _) => const BudgetsScreen()),
        GoRoute(path: '/recurring', builder: (_, _) => const RecurringScreen()),
        GoRoute(path: '/transfer', builder: (_, _) => const TransferScreen()),
        GoRoute(path: '/transfer/:id', builder: (_, st) => TransferScreen(transferId: int.tryParse(st.pathParameters['id']!))),
        GoRoute(path: '/sync', builder: (_, _) => const SyncScreen()),
        GoRoute(path: '/currencies', builder: (_, _) => const CurrenciesScreen()),
        GoRoute(path: '/settings/theme', builder: (_, _) => const ThemeScreen()),
        GoRoute(path: '/settings/gallery', builder: (_, _) => const GalleryScreen()),
        GoRoute(path: '/import', builder: (_, _) => const ImportLegacyScreen()),
        GoRoute(path: '/import-csv', builder: (_, _) => const CsvImportScreen()),
        GoRoute(path: '/backup', builder: (_, _) => const BackupScreen()),
      ],
    );

TxFilter _filterFrom(Map<String, String> q) {
  final from = DateTime.tryParse(q['from'] ?? ''), to = DateTime.tryParse(q['to'] ?? '');
  final acc = int.tryParse(q['account'] ?? '');
  final cat = q['cat'];
  return TxFilter(
    period: from != null && to != null ? Period.range(from, to) : null,
    accountIds: acc == null ? const {} : {acc},
    uncategorized: cat == 'none',
    categoryIds: int.tryParse(cat ?? '') == null ? const {} : {int.parse(cat!)},
  );
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final s = context.bs;
    return Scaffold(
      backgroundColor: s.bg,
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: s.dark ? Colors.black.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.7),
          border: Border(top: BorderSide(color: s.sheen.withValues(alpha: 0.08))),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.wb_sunny_outlined), selectedIcon: Icon(Icons.wb_sunny_rounded), label: 'Accueil'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long_rounded), label: 'Opérations'),
            NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights_rounded), label: 'Rapports'),
            NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune_rounded), label: 'Plus'),
          ],
        ),
      ),
    );
  }
}

class BudgetApp extends ConsumerStatefulWidget {
  const BudgetApp({super.key, required this.router});
  final GoRouter router;
  @override
  ConsumerState<BudgetApp> createState() => _BudgetAppState();
}

class _BudgetAppState extends ConsumerState<BudgetApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(lockProvider.notifier);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) lock.paused();
    if (state == AppLifecycleState.resumed) {
      lock.resumed();
      if (!kIsWeb) unawaited(runUpkeep(ref.read(databaseProvider)));
    }
  }

  @override
  void didChangePlatformBrightness() {
    ref.read(platformBrightnessProvider.notifier).set(
        WidgetsBinding.instance.platformDispatcher.platformBrightness);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(themeProvider);
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final platform = ref.watch(platformBrightnessProvider);
    final style = settings.styleAt(now, platform);
    final locked = ref.watch(lockProvider);
    return MaterialApp.router(
      title: 'Budget',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(style),
      themeAnimationDuration: const Duration(milliseconds: 600),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: widget.router,
      builder: (context, child) => Stack(children: [
        ?child,
        if (locked) const Positioned.fill(child: LockScreen()),
      ]),
    );
  }
}
