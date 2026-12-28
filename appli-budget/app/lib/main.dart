import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/home_widget.dart';
import 'core/upkeep.dart';
import 'data/connection/connection.dart';
import 'data/db.dart';
import 'data/demo.dart';
import 'features/security/lock.dart';
import 'features/sync/second_brain.dart';
import 'providers.dart';
import 'theme/theme_settings.dart';
import 'theme/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'fr';
  await initializeDateFormatting('fr');

  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase(await openConnection());

  var initial = '/';
  if (kIsWeb) {
    // Démo web : données inventées, et paramètres d'URL pour les captures
    // (?look=plasma&accent=neon&route=/reports, ou ?fam=nuit pour Familiar).
    await seedDemo(db);
    final q = Uri.base.queryParameters;
    final look = Look.values.where((l) => l.name == q['look']).firstOrNull;
    final accent = Accent.values.where((a) => a.name == q['accent']).firstOrNull;
    final fam = q['fam'];
    if (look != null || accent != null || fam != null) {
      await prefs.setString('theme_v1', jsonEncode(ThemeSettings(
        look: look ?? Look.nocturne,
        accent: accent ?? Accent.champagne,
        familiar: fam,
      ).toJson()));
    }
    initial = q['route'] ?? '/';
  } else {
    if (await db.getSetting('onboarded') == null) initial = '/welcome';
    // Échéances, sauvegarde automatique et rappels, sans bloquer l'affichage.
    unawaited(runUpkeep(db));
    // Widget d'écran d'accueil : suit le solde du compte choisi.
    watchHomeWidget(db);
  }
  await applySecureScreen(await db.getSetting('secureScreen') != '0');

  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    prefsProvider.overrideWithValue(prefs),
  ]);
  await container.read(lockProvider.notifier).init();
  // Envoi vers le second cerveau : actif même si son écran n'est jamais ouvert.
  container.listen(secondBrainProvider, (_, _) {});
  runApp(UncontrolledProviderScope(
    container: container,
    child: BudgetApp(router: buildRouter(initialLocation: initial)),
  ));
}
