import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notifications 100 % locales (aucun serveur). Android seulement.
///
/// Pour éviter une dépendance de plus (fuseau horaire du téléphone), on
/// programme les prochaines occurrences une par une, à l'instant exact
/// calculé en heure locale par Dart (les changements d'heure sont gérés).
/// Elles sont reprogrammées à chaque ouverture de l'appli.
class LocalNotifier {
  LocalNotifier._();
  static final instance = LocalNotifier._();
  final _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _dailyBase = 1000; // ids 1000..1029 : rappel quotidien
  static const _recurringBase = 2000; // ids 2000+ : récurrences à confirmer

  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    await _p.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    final android = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  NotificationDetails get _details => const NotificationDetails(
        android: AndroidNotificationDetails(
          'rappels',
          'Rappels',
          channelDescription: 'Rappel quotidien et paiements récurrents',
          importance: Importance.defaultImportance,
        ),
      );

  Future<void> _at(int id, DateTime local, String title, String body) => _p.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(local.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );

  /// Rappel « Pense à noter tes dépenses » pour les 30 prochains jours.
  Future<void> scheduleDaily({required bool enabled, required int hour, required int minute}) async {
    if (!supported) return;
    await init();
    for (var i = 0; i < 30; i++) {
      await _p.cancel(id: _dailyBase + i);
    }
    if (!enabled) return;
    final now = DateTime.now();
    var first = DateTime(now.year, now.month, now.day, hour, minute);
    if (!first.isAfter(now)) first = DateTime(now.year, now.month, now.day + 1, hour, minute);
    for (var i = 0; i < 30; i++) {
      final at = DateTime(first.year, first.month, first.day + i, hour, minute);
      await _at(_dailyBase + i, at, 'Budget', 'Pense à noter tes dépenses du jour ✦');
    }
  }

  /// Rappels des récurrences en mode « à confirmer ».
  Future<void> scheduleRecurring(List<(int ruleId, DateTime at, String label)> items) async {
    if (!supported) return;
    await init();
    for (var i = 0; i < 200; i++) {
      await _p.cancel(id: _recurringBase + i);
    }
    final now = DateTime.now();
    var i = 0;
    for (final (_, at, label) in items) {
      if (!at.isAfter(now) || i >= 200) continue;
      await _at(_recurringBase + i++, at, 'Paiement prévu', '$label : à confirmer dans l\'appli');
    }
  }
}
