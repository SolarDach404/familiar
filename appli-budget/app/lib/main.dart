import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/dates.dart';
import 'core/kv_store.dart';
import 'data/connection/connection.dart';
import 'data/database.dart';
import 'data/demo_seed.dart';
import 'data/planning.dart';
import 'data/providers.dart';
import 'data/repository.dart';
import 'features/backup/backup_screen.dart';
import 'features/recurring/notifications.dart';
import 'features/sync/second_brain.dart';
import 'theme/briefing.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'fr_FR';

  final AppDatabase db;
  final Map<String, String> settings;
  try {
    db = AppDatabase(await openConnection());
    if (isDemo) await seedDemo(db); // web seulement : données inventées
    settings = await Repository(db).loadSettings();
  } catch (e) {
    // Base illisible ou chiffrement indisponible : on n'ouvre JAMAIS une base en clair.
    runApp(_FatalError('$e'));
    return;
  }

  final container = ProviderContainer(overrides: [
    databaseProvider.overrideWithValue(db),
    keyValueStoreProvider.overrideWithValue(DbKeyValueStore(Repository(db), settings)),
  ]);
  if (isDemo) _applyDemoQuery(container);
  runApp(UncontrolledProviderScope(container: container, child: const BudgetApp()));
  container.listen(secondBrainProvider, (_, _) {}); // envoi vers le site, si l'appli est reliée
  unawaited(startupTasks(container));
}

/// Tâches de fond au démarrage : récurrences dues, notifications, sauvegarde auto.
Future<void> startupTasks(ProviderContainer c) async {
  final settings = c.read(appSettingsProvider);
  final plan = c.read(planningProvider);
  try {
    final due = await plan.materializeDue(DateTime.now());
    final toConfirm = due.where((d) => d.rule.mode == RecurringMode.remind).toList();
    if (toConfirm.isNotEmpty) {
      await Notifications.instance.show(
        Notifications.recurringBase,
        'Paiement${toConfirm.length > 1 ? 's' : ''} à confirmer',
        toConfirm.map((d) => d.rule.note.isEmpty ? 'Paiement récurrent' : d.rule.note).join(', '),
      );
    }
    await _scheduleRecurringReminders(c);
    if (settings['reminder.daily.enabled'] == '1') {
      await Notifications.instance.scheduleDaily(settings['reminder.daily.time'] ?? '20:00');
    }
  } catch (e) {
    debugPrint('Démarrage (récurrences/notifications) : $e');
  }
  try {
    await runAutoBackup(c.read(databaseProvider), settings, (v) => c.read(appSettingsProvider.notifier).set('backup.last', v));
  } catch (e) {
    debugPrint('Sauvegarde automatique : $e');
  }
}

/// Programme la prochaine notification de chaque paiement « à confirmer ».
Future<void> _scheduleRecurringReminders(ProviderContainer c) async {
  final rules = await c.read(planningProvider).watchRules().first;
  final now = DateTime.now();
  for (final r in rules) {
    final id = Notifications.recurringBase + 1 + r.id;
    if (!r.enabled || r.mode != RecurringMode.remind) {
      await Notifications.instance.cancel(id);
      continue;
    }
    final hm = r.time.split(':');
    DateTime atTime(DateTime d) => DateTime(d.year, d.month, d.day, int.tryParse(hm.first) ?? 9, int.tryParse(hm.last) ?? 0);
    final at = occurrences(r, today(), addDays(today(), 400)).map(atTime).where((t) => t.isAfter(now)).firstOrNull;
    if (at != null) {
      await Notifications.instance.scheduleAt(id, at, 'Paiement à confirmer',
          r.note.isEmpty ? 'Un paiement récurrent est prévu aujourd\'hui' : '${r.note} est prévu aujourd\'hui');
    }
  }
}

/// Démo web : `?theme=br-neon&look=plasma&route=/reports` (pour les captures automatiques).
void _applyDemoQuery(ProviderContainer c) {
  final q = Uri.base.queryParameters;
  final look = q['look'];
  if (look != null) c.read(themeControllerProvider.notifier).setLook(BriefingLook.byName(look));
  final theme = q['theme'];
  if (theme != null) c.read(themeControllerProvider.notifier).setTheme(theme);
  final route = q['route'];
  if (route != null) c.read(routerProvider).go(route);
}

class _FatalError extends StatelessWidget {
  const _FatalError(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Impossible d\'ouvrir la base chiffrée. Tes données ne sont pas effacées.\n\n'
                '${kDebugMode ? message : 'Redémarre le téléphone puis l\'appli. Si ça continue, restaure une sauvegarde.'}',
              ),
            ),
          ),
        ),
      );
}
