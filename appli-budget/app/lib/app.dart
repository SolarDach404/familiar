import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'data/providers.dart';
import 'features/accounts/accounts_screen.dart';
import 'features/backup/backup_screen.dart';
import 'features/budgets/budgets_screen.dart';
import 'features/categories/categories_screen.dart';
import 'features/currencies/currencies_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/forecast/forecast_screen.dart';
import 'features/import_csv/csv_import_screen.dart';
import 'features/import_legacy/import_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/recurring/recurring_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/security/lock.dart';
import 'features/security/security_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/style_screen.dart';
import 'features/settings/theme_gallery_screen.dart';
import 'features/sync/sync_screen.dart';
import 'features/transactions/quick_add_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'features/transfers/transfer_screen.dart';
import 'l10n/app_localizations.dart';
import 'theme/theme_controller.dart';
import 'theme/widgets/familiar_background.dart';

/// Rafraîchit le routeur quand « onboarded » change (premier lancement terminé).
class _OnboardedListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final _onboardedListenable = Provider<_OnboardedListenable>((ref) {
  final l = _OnboardedListenable();
  ref.listen(appSettingsProvider.select((s) => s['onboarded']), (_, _) => l.ping());
  ref.onDispose(l.dispose);
  return l;
});

final routerProvider = Provider<GoRouter>((ref) {
  bool onboarded() => ref.read(appSettingsProvider)['onboarded'] == '1';
  const allowedBeforeOnboarding = {'/welcome', '/import/mmbackup', '/backup'};
  return GoRouter(
    initialLocation: '/',
    refreshListenable: ref.watch(_onboardedListenable),
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!onboarded() && !allowedBeforeOnboarding.contains(loc)) return '/welcome';
      if (onboarded() && loc == '/welcome') return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const DashboardScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/transactions',
              builder: (_, s) {
                final cat = int.tryParse(s.uri.queryParameters['category'] ?? '');
                return cat == null ? const TransactionsScreen() : CategoryTransactionsPage(categoryId: cat);
              },
            ),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen())]),
        ],
      ),
      GoRoute(
        path: '/add',
        builder: (_, s) => QuickAddScreen(
          editing: s.extra is Txn ? s.extra as Txn : null,
          initialType: s.uri.queryParameters['type'] == 'income' ? TxType.income : TxType.expense,
        ),
      ),
      GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
      GoRoute(path: '/accounts', builder: (_, _) => const AccountsScreen()),
      GoRoute(path: '/transfer', builder: (_, _) => const TransferScreen()),
      GoRoute(path: '/categories', builder: (_, _) => const CategoriesScreen()),
      GoRoute(path: '/budgets', builder: (_, _) => const BudgetsScreen()),
      GoRoute(path: '/recurring', builder: (_, _) => const RecurringScreen()),
      GoRoute(path: '/forecast', builder: (_, _) => const ForecastScreen()),
      GoRoute(path: '/currencies', builder: (_, _) => const CurrenciesScreen()),
      GoRoute(path: '/settings/style', builder: (_, _) => const StyleScreen()),
      GoRoute(path: '/settings/gallery', builder: (_, _) => const ThemeGalleryScreen()),
      GoRoute(path: '/settings/security', builder: (_, _) => const SecurityScreen()),
      GoRoute(path: '/sync', builder: (_, _) => const SyncScreen()),
      GoRoute(path: '/backup', builder: (_, _) => const BackupScreen()),
      GoRoute(path: '/import/mmbackup', builder: (_, _) => const ImportLegacyScreen()),
      GoRoute(path: '/import/csv', builder: (_, _) => const CsvImportScreen()),
    ],
  );
});

/// Squelette à 4 onglets + bouton « ajouter » toujours à portée de pouce.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = shell.currentIndex;
    final l = AppLocalizations.of(context);
    final titles = [l.appTitle, l.tabTransactions, l.tabReports, l.tabMore];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[i]),
        actions: [
          if (i <= 1)
            IconButton(tooltip: 'Rechercher', onPressed: () => context.push('/search'), icon: const Icon(Icons.search_rounded)),
          if (i <= 1)
            IconButton(
              tooltip: 'Virement entre comptes',
              onPressed: () => context.push('/transfer'),
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
          IconButton(
            tooltip: 'Thème suivant',
            onPressed: () => ref.read(themeControllerProvider.notifier).nextTheme(),
            icon: const Icon(Icons.palette_outlined),
          ),
        ],
      ),
      body: shell,
      floatingActionButton: i == 3
          ? null
          : FloatingActionButton.large(
              tooltip: l.addExpense,
              onPressed: () => context.push('/add'),
              child: const Icon(Icons.add_rounded),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: (n) => shell.goBranch(n, initialLocation: n == i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: l.tabHome),
          NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long_rounded), label: l.tabTransactions),
          NavigationDestination(
              icon: const Icon(Icons.pie_chart_outline_rounded), selectedIcon: const Icon(Icons.pie_chart_rounded), label: l.tabReports),
          NavigationDestination(icon: const Icon(Icons.more_horiz_rounded), label: l.tabMore),
        ],
      ),
    );
  }
}

class BudgetApp extends ConsumerWidget {
  const BudgetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).appTitle,
      debugShowCheckedModeBanner: false,
      theme: ref.watch(familiarThemeDataProvider),
      themeAnimationDuration: ref.watch(themeAnimationDurationProvider),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (c, child) => FamiliarBackground(child: LockGate(child: child!)),
    );
  }
}
