import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/activity_entities.dart';

/// Parameters for logging a workout or physical activity entry.
class LogActivityParams extends Equatable {
  const LogActivityParams({
    required this.activityType,
    required this.title,
    required this.durationMinutes,
    required this.caloriesBurned,
    this.notes,
    this.performedAt,
  });

  final ActivityType activityType;
  final String title;
  final int durationMinutes;
  final double caloriesBurned;
  final String? notes;
  final DateTime? performedAt;

  @override
  List<Object?> get props => [
        activityType,
        title,
        durationMinutes,
        caloriesBurned,
        notes,
        performedAt,
      ];
}

/// Domain repository contract for workout and activity tracking.
abstract interface class ActivitiesRepository {
  Future<Either<Failure, DailyActivitySummary>> getDailyActivities({
    String? date,
    String? tz,
  });

  Future<Either<Failure, ActivityLog>> logActivity(LogActivityParams params);

  Future<Either<Failure, void>> deleteActivity(String activityId);
}
