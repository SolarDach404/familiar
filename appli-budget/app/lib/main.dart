import 'dart:convert';

import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/home_widget.dart';
import 'core/notifications.dart';
import 'data/connection/connection.dart';
import 'data/db.dart';
import 'data/demo.dart';
import 'features/backup/auto_backup.dart';
import 'features/recurring/engine.dart';
import 'features/security/lock.dart';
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
    await processDueRecurring(db);
    // Widget d'écran d'accueil : suit le solde du compte choisi.
    watchHomeWidget(db);
    // Tâches de fond légères, sans bloquer l'affichage.
    () async {
      try {
        await runAutoBackupIfDue(db);
        await LocalNotifier.instance.init();
        final on = await db.getSetting('dailyReminderOn') == '1';
        final t = (await db.getSetting('dailyReminder') ?? '20:00').split(':');
        await LocalNotifier.instance.scheduleDaily(enabled: on, hour: int.parse(t[0]), minute: int.parse(t[1]));
        final rules = await (db.select(db.recurringRules)
              ..where((r) => r.active.equals(true) & r.mode.equalsValue(RecurringMode.remind)))
            .get();
        await LocalNotifier.instance.scheduleRecurring([
          for (final r in rules)
            (r.id, DateTime(r.nextDate.year, r.nextDate.month, r.nextDate.day, r.hour, r.minute), r.note.isEmpty ? 'Récurrence' : r.note),
        ]);
      } catch (e) {
        debugPrint('Tâche de fond : $e');
      }
    }();
  }
  await applySecureScreen(await db.getSetting('secureScreen') != '0');

  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    prefsProvider.overrideWithValue(prefs),
  ]);
  await container.read(lockProvider.notifier).init();
  runApp(UncontrolledProviderScope(
    container: container,
    child: BudgetApp(router: buildRouter(initialLocation: initial)),
  ));
}
