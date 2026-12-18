import '../entities/meal_schedule.dart';

/// Domain port for scheduling local daily meal reminder notifications.
abstract interface class MealScheduleNotificationService {
  Future<bool> requestPermissions();

  Future<void> syncSchedules(List<MealSchedule> schedules);

  Future<void> cancelAll();
}
