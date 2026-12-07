import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notifications 100 % locales (aucun serveur, aucun service Google).
class Notifications {
  Notifications._();
  static final instance = Notifications._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const dailyId = 1;
  static const budgetBase = 1000;
  static const recurringBase = 2000;

  static const _channel = AndroidNotificationDetails(
    'budget_rappels',
    'Rappels',
    channelDescription: 'Rappel quotidien, paiements à confirmer, budgets',
    importance: Importance.defaultImportance,
  );
  static const _details = NotificationDetails(android: _channel);

  Future<void> init() async {
    if (_ready || kIsWeb) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Europe/Paris'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  /// Rappel quotidien « Pense à noter tes dépenses » à [hhmm] (`HH:mm`).
  Future<void> scheduleDaily(String hhmm) async {
    if (kIsWeb) return;
    await init();
    final parts = hhmm.split(':');
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      id: dailyId,
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Mon budget',
      body: 'Pense à noter tes dépenses du jour.',
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  /// Notification unique à une date précise (rappel d'un paiement récurrent).
  Future<void> scheduleAt(int id, DateTime at, String title, String body) async {
    if (kIsWeb) return;
    await init();
    final when = tz.TZDateTime.from(at, tz.local);
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: when,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
  }

  Future<void> cancel(int id) async {
    if (kIsWeb) return;
    await init();
    await _plugin.cancel(id: id);
  }

  Future<void> show(int id, String title, String body) async {
    if (kIsWeb) return;
    await init();
    await _plugin.show(id: id, title: title, body: body, notificationDetails: _details);
  }
}
