import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/services/rest_timer_notification_service.dart';

/// Local notification adapter for background workout rest timer alerts.
class LocalRestTimerNotificationService
    implements RestTimerNotificationService {
  LocalRestTimerNotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _restNotificationId = 3101;
  static const String _channelId = 'fitcore_rest_timer';
  static const String _channelName = 'Temporizador de descanso';
  static const String _channelDescription =
      'Aviso al finalizar tu tiempo de descanso entre series.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } on PlatformException {
      // Ignore in headless/unsupported test environments.
    } catch (_) {
      // Ignore initialization errors in non-mobile runners.
    }
  }

  @override
  Future<void> scheduleRestComplete(Duration remaining) async {
    if (remaining <= Duration.zero) return;
    await _ensureInitialized();
    try {
      await _plugin.cancel(id: _restNotificationId);
      final scheduledAt = tz.TZDateTime.now(tz.local).add(remaining);
      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      );
      const details = NotificationDetails(android: androidDetails);
      await _plugin.zonedSchedule(
        id: _restNotificationId,
        title: 'Descanso completado',
        body: 'Listo para tu siguiente serie en FitCore.',
        scheduledDate: scheduledAt,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } on PlatformException {
      // Ignore in headless/unsupported environments.
    } catch (_) {
      // Ignore scheduling failures in widget tests.
    }
  }

  @override
  Future<void> cancelRestComplete() async {
    await _ensureInitialized();
    try {
      await _plugin.cancel(id: _restNotificationId);
    } on PlatformException {
      // Ignore.
    } catch (_) {
      // Ignore.
    }
  }
}
