import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/utils/timezone_provider.dart';
import '../../domain/entities/water_reminder.dart';
import '../../domain/services/water_reminder_scheduler.dart';

/// Local notification scheduler backed by [FlutterLocalNotificationsPlugin].
class LocalWaterReminderScheduler implements WaterReminderScheduler {
  LocalWaterReminderScheduler({
    FlutterLocalNotificationsPlugin? plugin,
    TimezoneProvider? timezoneProvider,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _timezoneProvider = timezoneProvider;

  static const int _todayIdOffset = 1000;
  static const int _tomorrowIdOffset = 2000;
  static const String _channelId = 'fitcore_hydration_reminders';
  static const String _channelName = 'Recordatorios de hidratación';
  static const String _channelDescription =
      'Avisos periódicos para mantener tu meta diaria de agua.';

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
        } catch (_) {
          // Keep default tz.local if the reported zone is unrecognized.
        }
      }
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const initSettings = InitializationSettings(android: androidSettings);
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } on PlatformException {
      // Ignore in unsupported/headless environments.
    } catch (_) {
      // Ignore initialization errors in non-mobile test runners.
    }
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
  Future<void> syncSchedule({
    required WaterReminder reminder,
    required int consumedMl,
    required int targetMl,
    DateTime? now,
  }) async {
    await _ensureInitialized();
    await cancelAll();

    if (!reminder.isEnabled) {
      return;
    }

    final current = now ?? DateTime.now();
    final slots = reminder.scheduledMinutes();
    if (slots.isEmpty) return;

    final goalReached = targetMl > 0 && consumedMl >= targetMl;

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );
    const details = NotificationDetails(android: androidDetails);

    final today = DateTime(current.year, current.month, current.day);
    final tomorrow = today.add(const Duration(days: 1));

    for (var i = 0; i < slots.length; i++) {
      final minuteOfDay = slots[i];
      final hour = minuteOfDay ~/ 60;
      final minute = minuteOfDay % 60;

      if (!goalReached) {
        final todayTarget = DateTime(
          today.year,
          today.month,
          today.day,
          hour,
          minute,
        );
        if (todayTarget.isAfter(current)) {
          await _scheduleAt(
            id: _todayIdOffset + i,
            when: todayTarget,
            details: details,
          );
        }
      }

      // Always schedule next active day's window so day rollover resumes automatically.
      final tomorrowTarget = DateTime(
        tomorrow.year,
        tomorrow.month,
        tomorrow.day,
        hour,
        minute,
      );
      await _scheduleAt(
        id: _tomorrowIdOffset + i,
        when: tomorrowTarget,
        details: details,
      );
    }
  }

  Future<void> _scheduleAt({
    required int id,
    required DateTime when,
    required NotificationDetails details,
  }) async {
    try {
      final tzDate = tz.TZDateTime.from(when, tz.local);
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
      if (androidImpl != null) {
        try {
          final canExact = await androidImpl.canScheduleExactNotifications();
          if (canExact == true) {
            scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
          }
        } catch (_) {
          scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
        }
      }

      try {
        await _plugin.zonedSchedule(
          id: id,
          title: 'Hora de hidratarte',
          body: 'Toma un vaso de agua para avanzar hacia tu meta diaria.',
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
        );
      } on PlatformException {
        if (scheduleMode != AndroidScheduleMode.inexactAllowWhileIdle) {
          await _plugin.zonedSchedule(
            id: id,
            title: 'Hora de hidratarte',
            body: 'Toma un vaso de agua para avanzar hacia tu meta diaria.',
            scheduledDate: tzDate,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    } on PlatformException {
      // Ignore scheduling failures when permissions are restricted.
    } catch (_) {
      // Ignore in unsupported environments.
    }
  }

  @override
  Future<void> cancelTodayRemaining({DateTime? now}) async {
    await _ensureInitialized();
    for (var i = 0; i < 64; i++) {
      try {
        await _plugin.cancel(id: _todayIdOffset + i);
      } on PlatformException {
        break;
      } catch (_) {
        break;
      }
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ensureInitialized();
    try {
      await _plugin.cancelAll();
    } on PlatformException {
      // Ignore in restricted environments.
    } catch (_) {
      // Ignore in unsupported environments.
    }
  }
}
