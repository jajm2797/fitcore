import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../entities/activity_entities.dart';
import '../repositories/activities_repository.dart';

/// Fetches the daily workout and activity summary in the user's local timezone.
class GetDailyActivitiesUseCase {
  const GetDailyActivitiesUseCase(this._repository, this._timezoneProvider);

  final ActivitiesRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, DailyActivitySummary>> call({
    String? date,
    String? tz,
  }) async {
    final resolvedTz = tz ?? await _timezoneProvider.getLocalTimezone();
    return _repository.getDailyActivities(date: date, tz: resolvedTz);
  }
}

/// Validates and records a workout or physical activity entry.
class LogActivityUseCase {
  const LogActivityUseCase(this._repository);

  final ActivitiesRepository _repository;

  Future<Either<Failure, ActivityLog>> call(LogActivityParams params) {
    final trimmedTitle = params.title.trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 160) {
      return Future.value(
        const Left(
          ValidationFailure(
            'El título de la actividad debe tener entre 1 y 160 caracteres.',
          ),
        ),
      );
    }
    if (params.durationMinutes < 1 || params.durationMinutes > 720) {
      return Future.value(
        const Left(
          ValidationFailure(
            'La duración debe estar entre 1 y 720 minutos.',
          ),
        ),
      );
    }
    if (params.caloriesBurned < 0 || params.caloriesBurned > 5000) {
      return Future.value(
        const Left(
          ValidationFailure(
            'Las calorías quemadas deben estar entre 0 y 5000 kcal.',
          ),
        ),
      );
    }
    final trimmedNotes = params.notes?.trim();
    if (trimmedNotes != null && trimmedNotes.length > 500) {
      return Future.value(
        const Left(
          ValidationFailure('Las notas no pueden superar 500 caracteres.'),
        ),
      );
    }

    return _repository.logActivity(
      LogActivityParams(
        activityType: params.activityType,
        title: trimmedTitle,
        durationMinutes: params.durationMinutes,
        caloriesBurned: params.caloriesBurned,
        notes: (trimmedNotes == null || trimmedNotes.isEmpty)
            ? null
            : trimmedNotes,
        performedAt: params.performedAt,
      ),
    );
  }
}

/// Deletes an activity log owned by the current user.
class DeleteActivityUseCase {
  const DeleteActivityUseCase(this._repository);

  final ActivitiesRepository _repository;

  Future<Either<Failure, void>> call(String activityId) {
    return _repository.deleteActivity(activityId);
  }
}
