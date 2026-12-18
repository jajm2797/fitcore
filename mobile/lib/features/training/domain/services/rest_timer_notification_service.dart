/// Schedules and cancels background local notifications for the workout rest timer.
abstract interface class RestTimerNotificationService {
  Future<void> scheduleRestComplete(Duration remaining);
  Future<void> cancelRestComplete();
}
