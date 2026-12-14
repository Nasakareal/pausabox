import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Programa un unico recordatorio local 24 horas despues de la ultima apertura.
class InactivityReminderService {
  InactivityReminderService._();

  static final InactivityReminderService instance =
      InactivityReminderService._();

  static const Duration reminderDelay = Duration(hours: 24);
  static const int _notificationId = 2401;
  static const int _dailyRewardNotificationId = 1000;
  static const String _channelId = 'inactivity_reminders';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  Future<void>? _initialization;
  Future<void> _pendingOperation = Future<void>.value();

  bool get _isSupportedMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Cancela cualquier aviso anterior y mueve el recordatorio 24 horas.
  Future<void> refresh() {
    if (!_isSupportedMobilePlatform) {
      return Future<void>.value();
    }

    _pendingOperation = _pendingOperation
        .then((_) => _refreshInternal())
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint('No se pudo programar el recordatorio local: $error');
        });
    return _pendingOperation;
  }

  Future<void> _refreshInternal() async {
    await (_initialization ??= _initialize());

    final permissionGranted = await _requestPermission();
    await _notifications.cancel(id: _notificationId);
    await _notifications.cancel(id: _dailyRewardNotificationId);
    if (!permissionGranted) {
      return;
    }

    await _notifications.zonedSchedule(
      id: _notificationId,
      title: '¿Hacemos una pausa?',
      body: 'PausaBox te espera con juegos cortos para desconectar un momento.',
      scheduledDate: tz.TZDateTime.now(tz.local).add(reminderDelay),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Recordatorios de PausaBox',
          channelDescription: 'Avisos cuando llevas un dia sin abrir PausaBox.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'inactivity_reminder',
    );

    final now = tz.TZDateTime.now(tz.local);
    var nextReward = tz.TZDateTime(tz.local, now.year, now.month, now.day, 10);
    if (!nextReward.isAfter(now)) {
      nextReward = nextReward.add(const Duration(days: 1));
    }
    await _notifications.zonedSchedule(
      id: _dailyRewardNotificationId,
      title: '¡Tu regalo diario está listo!',
      body: 'Abre PausaBox y reclama 100 monedas gratis para tu refugio.',
      scheduledDate: nextReward,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Recordatorios de PausaBox',
          channelDescription: 'Avisos y regalos diarios de PausaBox.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'daily_reward',
    );
  }

  Future<void> _initialize() async {
    tz.initializeTimeZones();
    try {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTimezone.identifier));
    } catch (error) {
      // UTC sigue siendo valido para un retraso relativo de 24 horas.
      debugPrint('No se pudo detectar la zona horaria local: $error');
    }

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_pausabox'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _notifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }

    return await _notifications
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: false, sound: true) ??
        false;
  }
}
