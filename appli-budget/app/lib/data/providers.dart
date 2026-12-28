import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/kv_store.dart';
import 'category_repository.dart';
import 'database.dart';
import 'planning.dart';
import 'repository.dart';

/// La base ouverte (surchargée dans `main.dart`).
final databaseProvider = Provider<AppDatabase>((ref) => throw UnimplementedError('databaseProvider non fourni'));

final repositoryProvider = Provider<Repository>((ref) => Repository(ref.watch(databaseProvider)));
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) => CategoryRepository(ref.watch(databaseProvider)));
final planningProvider =
    Provider<PlanningRepository>((ref) => PlanningRepository(ref.watch(databaseProvider), ref.watch(repositoryProvider)));

/// Réglages stockés dans la table `settings` (cache mémoire + écriture en base).
class DbKeyValueStore extends KeyValueStore {
  DbKeyValueStore(this.repo, Map<String, String> initial) : _cache = {...initial};
  final Repository repo;
  final Map<String, String> _cache;

  @override
  String? get(String key) => _cache[key];

  /// Remplace tout le cache (après une restauration, la table settings a changé).
  void replaceAll(Map<String, String> values) => _cache
    ..clear()
    ..addAll(values);

  @override
  Future<void> set(String key, String? value) async {
    value == null ? _cache.remove(key) : _cache[key] = value;
    await repo.setSetting(key, value);
  }
}

/// Réglages réactifs de l'appli (devise, début du mois, rappels…).
class AppSettings extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    final kv = ref.watch(keyValueStoreProvider);
    return {for (final k in _keys) if (kv.get(k) != null) k: kv.get(k)!};
  }

  static const _keys = [
    'mainCurrency', 'monthStartDay', 'onboarded', 'reminder.daily.enabled', 'reminder.daily.time', //
    'security.lockEnabled', 'security.biometric', 'security.lockDelaySec', 'security.flagSecure',
    'security.sync.code', 'security.sync.last',
    'rates.online', 'backup.auto', 'backup.keep', 'backup.dir', 'backup.last',
  ];

  Future<void> set(String key, String? value) async {
    await ref.read(keyValueStoreProvider).set(key, value);
    final next = {...state};
    value == null ? next.remove(key) : next[key] = value;
    state = next;
  }

  String get mainCurrency => state['mainCurrency'] ?? 'EUR';
  int get monthStartDay => int.tryParse(state['monthStartDay'] ?? '') ?? 1;
}

final appSettingsProvider = NotifierProvider<AppSettings, Map<String, String>>(AppSettings.new);

final mainCurrencyProvider = Provider<String>((ref) => ref.watch(appSettingsProvider)['mainCurrency'] ?? 'EUR');
final monthStartDayProvider =
    Provider<int>((ref) => int.tryParse(ref.watch(appSettingsProvider)['monthStartDay'] ?? '') ?? 1);

// ---------- Données observées ----------
final accountsProvider = StreamProvider<List<Account>>((ref) => ref.watch(repositoryProvider).watchAccounts());
final allAccountsProvider =
    StreamProvider<List<Account>>((ref) => ref.watch(repositoryProvider).watchAccounts(includeArchived: true));
final balancesProvider = StreamProvider<Map<int, int>>((ref) => ref.watch(repositoryProvider).watchBalances());
final categoriesProvider =
    StreamProvider<List<Category>>((ref) => ref.watch(categoryRepositoryProvider).watchAll(includeArchived: true));
final budgetsProvider = StreamProvider<Map<int, int>>((ref) => ref.watch(categoryRepositoryProvider).watchBudgets());

/// Période affichée (accueil, opérations, rapports).
class PeriodState extends Notifier<Period> {
  @override
  Period build() => Period.around(PeriodKind.month, DateTime.now(), monthStartDay: ref.watch(monthStartDayProvider));

  void setKind(PeriodKind k) =>
      state = Period.around(k, k == PeriodKind.custom ? state.start : DateTime.now(), monthStartDay: ref.read(monthStartDayProvider));

  void shift(int n) => state = state.shift(n, monthStartDay: ref.read(monthStartDayProvider));

  void setCustom(DateTime start, DateTime end) => state = Period(PeriodKind.custom, start, end);

  void reset() => state = Period.around(state.kind == PeriodKind.custom ? PeriodKind.month : state.kind, DateTime.now(),
      monthStartDay: ref.read(monthStartDayProvider));
}

final periodProvider = NotifierProvider<PeriodState, Period>(PeriodState.new);

final periodTransactionsProvider = StreamProvider<List<TxView>>((ref) {
  final p = ref.watch(periodProvider);
  return ref.watch(repositoryProvider).watchTransactions(TxFilter(fromDay: p.startKey, toDay: p.endKey));
});
