import 'package:equatable/equatable.dart';

/// Supported physical activity and workout categories.
enum ActivityType {
  strength('strength', 'Fuerza'),
  cardio('cardio', 'Cardio'),
  hiit('hiit', 'HIIT'),
  walking('walking', 'Caminata'),
  mobility('mobility', 'Movilidad'),
  sport('sport', 'Deporte');

  const ActivityType(this.apiValue, this.labelEs);

  final String apiValue;
  final String labelEs;

  static ActivityType fromApi(String raw) {
    return ActivityType.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => ActivityType.strength,
    );
  }
}

/// Domain entity representing a persisted workout or physical activity session.
class ActivityLog extends Equatable {
  const ActivityLog({
    required this.id,
    required this.userId,
    required this.activityType,
    required this.title,
    required this.durationMinutes,
    required this.caloriesBurned,
    this.notes,
    required this.performedAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final ActivityType activityType;
  final String title;
  final int durationMinutes;
  final double caloriesBurned;
  final String? notes;
  final DateTime performedAt;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        activityType,
        title,
        durationMinutes,
        caloriesBurned,
        notes,
        performedAt,
        createdAt,
      ];
}

/// Daily workout and activity summary for a single local date.
class DailyActivitySummary extends Equatable {
  const DailyActivitySummary({
    required this.date,
    required this.totalCaloriesBurned,
    required this.totalDurationMinutes,
    required this.activities,
  });

  const DailyActivitySummary.empty({this.date = ''})
      : totalCaloriesBurned = 0,
        totalDurationMinutes = 0,
        activities = const [];

  final String date;
  final double totalCaloriesBurned;
  final int totalDurationMinutes;
  final List<ActivityLog> activities;

  @override
  List<Object?> get props => [
        date,
        totalCaloriesBurned,
        totalDurationMinutes,
        activities,
      ];
}
