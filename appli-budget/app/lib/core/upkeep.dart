import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/foundation.dart';

import '../data/db.dart';
import '../features/backup/auto_backup.dart';
import '../features/recurring/engine.dart';
import 'notifications.dart';
import 'period.dart';

DateTime? _lastRun;

/// Travail quotidien : échéances récurrentes, sauvegarde automatique, rappels.
///
/// Appelé au lancement et à chaque retour dans l'appli : Android peut la garder ouverte
/// plusieurs jours sans la relancer. Sans [force], ne fait rien deux fois le même jour.
Future<void> runUpkeep(AppDatabase db, {bool force = false, DateTime? now}) async {
  final today = dateOnly(now ?? DateTime.now());
  if (!force && _lastRun == today) return;
  _lastRun = today;
  try {
    await processDueRecurring(db, now: now);
    await runAutoBackupIfDue(db);
    await scheduleReminders(db);
  } catch (e) {
    debugPrint('Tâche de fond : $e');
  }
}

/// Reprogramme le rappel quotidien et ceux des récurrences à confirmer.
Future<void> scheduleReminders(AppDatabase db) async {
  final notifier = LocalNotifier.instance;
  if (!notifier.supported) return;
  final on = await db.getSetting('dailyReminderOn') == '1';
  final t = (await db.getSetting('dailyReminder') ?? '20:00').split(':');
  await notifier.scheduleDaily(enabled: on, hour: int.parse(t[0]), minute: int.parse(t[1]));
  final rules = await (db.select(db.recurringRules)
        ..where((r) => r.active.equals(true) & r.mode.equalsValue(RecurringMode.remind)))
      .get();
  await notifier.scheduleRecurring([
    for (final r in rules)
      (r.id, DateTime(r.nextDate.year, r.nextDate.month, r.nextDate.day, r.hour, r.minute), r.note.isEmpty ? 'Récurrence' : r.note),
  ]);
}
