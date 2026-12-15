import '../entities/water_reminder.dart';

/// Abstract local notification scheduler for hydration reminders.
abstract interface class WaterReminderScheduler {
  /// Requests OS notification permissions when needed; returns false if denied or unsupported.
  Future<bool> requestPermissions();

  /// Synchronizes local notifications with [reminder] and daily progress.
  ///
  /// When [consumedMl] >= [targetMl], remaining reminders for today are cancelled
  /// and only tomorrow's window (if enabled) is scheduled.
  Future<void> syncSchedule({
    required WaterReminder reminder,
    required int consumedMl,
    required int targetMl,
    DateTime? now,
  });

  /// Cancels any remaining reminders for today.
  Future<void> cancelTodayRemaining({DateTime? now});

  /// Cancels all scheduled hydration reminders.
  Future<void> cancelAll();
}
