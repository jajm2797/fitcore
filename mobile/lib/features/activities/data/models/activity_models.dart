import '../../domain/entities/activity_entities.dart';

/// Data transfer model for [ActivityLog].
class ActivityLogModel {
  const ActivityLogModel({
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
  final String activityType;
  final String title;
  final int durationMinutes;
  final double caloriesBurned;
  final String? notes;
  final DateTime performedAt;
  final DateTime createdAt;

  factory ActivityLogModel.fromJson(Map<String, dynamic> json) {
    return ActivityLogModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      activityType: json['activity_type'] as String,
      title: json['title'] as String,
      durationMinutes: (json['duration_minutes'] as num).toInt(),
      caloriesBurned: (json['calories_burned'] as num).toDouble(),
      notes: json['notes'] as String?,
      performedAt: DateTime.parse(json['performed_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  ActivityLog toEntity() => ActivityLog(
        id: id,
        userId: userId,
        activityType: ActivityType.fromApi(activityType),
        title: title,
        durationMinutes: durationMinutes,
        caloriesBurned: caloriesBurned,
        notes: notes,
        performedAt: performedAt,
        createdAt: createdAt,
      );
}

/// Data transfer model for [DailyActivitySummary].
class DailyActivitySummaryModel {
  const DailyActivitySummaryModel({
    required this.date,
    required this.totalCaloriesBurned,
    required this.totalDurationMinutes,
    required this.activities,
  });

  final String date;
  final double totalCaloriesBurned;
  final int totalDurationMinutes;
  final List<ActivityLogModel> activities;

  factory DailyActivitySummaryModel.fromJson(Map<String, dynamic> json) {
    final rawList = (json['activities'] as List<dynamic>?) ?? const [];
    return DailyActivitySummaryModel(
      date: (json['date'] as String?) ?? '',
      totalCaloriesBurned:
          ((json['total_calories_burned'] as num?) ?? 0).toDouble(),
      totalDurationMinutes:
          ((json['total_duration_minutes'] as num?) ?? 0).toInt(),
      activities: rawList
          .whereType<Map<String, dynamic>>()
          .map(ActivityLogModel.fromJson)
          .toList(growable: false),
    );
  }

  DailyActivitySummary toEntity() => DailyActivitySummary(
        date: date,
        totalCaloriesBurned: totalCaloriesBurned,
        totalDurationMinutes: totalDurationMinutes,
        activities: activities.map((e) => e.toEntity()).toList(growable: false),
      );
}
