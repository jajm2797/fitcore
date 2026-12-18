import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/utils/timezone_provider.dart';
import '../../domain/entities/meal_schedule.dart';
import '../../domain/services/meal_schedule_notification_service.dart';

/// Local daily notification scheduler for meal schedules.
/// Uses dedicated IDs `4100..4107` and channel `fitcore_meal_schedules` so it
/// never collides with hydration reminders (`1000..2999`) or rest timer (`3101`).
class LocalMealScheduleNotificationService
    implements MealScheduleNotificationService {
  LocalMealScheduleNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    TimezoneProvider? timezoneProvider,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _timezoneProvider = timezoneProvider;

  static const int _baseNotificationId = 4100;
  static const int _maxScheduleSlots = 8;
  static const String _channelId = 'fitcore_meal_schedules';
  static const String _channelName = 'Horarios de comida';
  static const String _channelDescription =
      'Recordatorios diarios para registrar tus comidas a tiempo.';

  final FlutterLocalNotificationsPlugin _plugin;
  final TimezoneProvider? _timezoneProvider;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      final tzName = await _timezoneProvider?.getLocalTimezone();
      if (tzName != null && tzName.isNotEmpty) {
        try {
          tz.setLocalLocation(tz.getLocation(tzName));
        } catch (_) {}
      }
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } on PlatformException {
      // Ignore in headless/test runners.
    } catch (_) {}
  }

  @override
  Future<bool> requestPermissions() async {
    await _ensureInitialized();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl == null) return true;
      final granted = await androidImpl.requestNotificationsPermission();
      if (granted != null) return granted;
      final enabled = await androidImpl.areNotificationsEnabled();
      return enabled ?? true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    for (var i = 0; i < _maxScheduleSlots; i++) {
      try {
        await _plugin.cancel(id: _baseNotificationId + i);
      } catch (_) {}
    }
  }

  @override
  Future<void> syncSchedules(List<MealSchedule> schedules) async {
    await _ensureInitialized();
    await cancelAll();

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const details = NotificationDetails(android: androidDetails);

    final now = DateTime.now();
    for (var i = 0; i < schedules.length && i < _maxScheduleSlots; i++) {
      final schedule = schedules[i];
      if (!schedule.enabled) continue;

      final parts = schedule.scheduledTime.split(':');
      if (parts.length != 2) continue;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) continue;

      var target = DateTime(now.year, now.month, now.day, hour, minute);
      if (!target.isAfter(now)) {
        target = target.add(const Duration(days: 1));
      }

      try {
        final scheduled = tz.TZDateTime.from(target, tz.local);
        await _plugin.zonedSchedule(
          id: _baseNotificationId + i,
          title: 'Hora de ${schedule.label.toLowerCase()}',
          body: 'Registra tu ${schedule.label.toLowerCase()} en FitCore.',
          scheduledDate: scheduled,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } on PlatformException {
        // Ignore platform scheduling errors in isolated environments.
      } catch (_) {}
    }
  }
}
