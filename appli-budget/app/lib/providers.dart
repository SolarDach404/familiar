import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/db.dart';
import 'data/repo.dart';
import 'theme/theme_settings.dart';

/// Base de données : fournie au démarrage (voir main.dart).
final databaseProvider =
    Provider<AppDatabase>((ref) => throw UnimplementedError());

final prefsProvider =
    Provider<SharedPreferences>((ref) => throw UnimplementedError());

final repoProvider = Provider<Repo>((ref) => Repo(ref.watch(databaseProvider)));

/// Change à chaque écriture en base : les écrans qui le surveillent se
/// recalculent automatiquement.
final dbTickProvider = StreamProvider<int>((ref) async* {
  final db = ref.watch(databaseProvider);
  var n = 0;
  yield n;
  await for (final _ in db.tableUpdates()) {
    yield ++n;
  }
});

/// Lecture de données qui se rafraîchit à chaque écriture.
FutureProvider<T> dbQuery<T>(Future<T> Function(Repo repo) read) =>
    FutureProvider<T>((ref) {
      ref.watch(dbTickProvider);
      return read(ref.watch(repoProvider));
    });

final mainCurrencyProvider = dbQuery((r) => r.mainCurrency());
final monthStartDayProvider = dbQuery((r) => r.monthStartDay());
final accountsProvider = dbQuery((r) => r.balances());
final allAccountsProvider = dbQuery((r) => r.balances(includeArchived: true));
final categoriesProvider = dbQuery((r) => r.categories(includeArchived: true));

/// Réglage texte en base, réactif.
final settingProvider = FutureProvider.family<String?, String>((ref, key) {
  ref.watch(dbTickProvider);
  return ref.watch(databaseProvider).getSetting(key);
});

// ======================= Thème =======================

class ThemeController extends Notifier<ThemeSettings> {
  static const _key = 'theme_v1';

  @override
  ThemeSettings build() {
    final raw = ref.watch(prefsProvider).getString(_key);
    if (raw == null) return const ThemeSettings();
    try {
      return ThemeSettings.fromJson(
          (jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return const ThemeSettings();
    }
  }

  void set(ThemeSettings s) {
    state = s;
    ref.read(prefsProvider).setString(_key, jsonEncode(s.toJson()));
  }

  void update(ThemeSettings Function(ThemeSettings) f) => set(f(state));
}

final themeProvider =
    NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);

/// Heure courante, rafraîchie chaque minute (thème automatique selon l'heure).
final clockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
});

/// Luminosité du système (pour « suivre le système »).
final platformBrightnessProvider = StateBrightness.provider;

class StateBrightness extends Notifier<Brightness> {
  static final provider =
      NotifierProvider<StateBrightness, Brightness>(StateBrightness.new);
  @override
  Brightness build() =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness;
  void set(Brightness b) => state = b;
}
