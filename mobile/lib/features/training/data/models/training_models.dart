import '../../domain/entities/training_entities.dart';

class ExerciseItemModel {
  const ExerciseItemModel._();

  static ExerciseItem fromJson(Map<String, dynamic> json) {
    return ExerciseItem(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String?,
      name: json['name'] as String? ?? '',
      muscleGroup: MuscleGroup.fromApi(json['muscle_group'] as String? ?? ''),
      instructions: json['instructions'] as String?,
      visualCue: json['visual_cue'] as String?,
    );
  }
}

class RoutineExerciseSlotModel {
  const RoutineExerciseSlotModel._();

  static RoutineExerciseSlot fromJson(Map<String, dynamic> json) {
    final exJson = json['exercise'] as Map<String, dynamic>?;
    return RoutineExerciseSlot(
      id: json['id'] as String? ?? '',
      exerciseId: json['exercise_id'] as String? ?? '',
      exercise: exJson != null ? ExerciseItemModel.fromJson(exJson) : null,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      targetSets: (json['target_sets'] as num?)?.toInt() ?? 3,
      targetReps: json['target_reps'] as String? ?? '8-12',
      restSeconds: (json['rest_seconds'] as num?)?.toInt() ?? 90,
    );
  }
}

class WeeklyRoutineDayModel {
  const WeeklyRoutineDayModel._();

  static WeeklyRoutineDay fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'] as List<dynamic>? ?? const [];
    return WeeklyRoutineDay(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      weekday: (json['weekday'] as num?)?.toInt() ?? 1,
      title: json['title'] as String? ?? '',
      includeDailySpinning: json['include_daily_spinning'] as bool? ?? false,
      updatedAt:
          DateTime.tryParse(json['updated_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
      exercises: rawExercises
          .whereType<Map<String, dynamic>>()
          .map(RoutineExerciseSlotModel.fromJson)
          .toList(),
    );
  }
}

class WorkoutSetLogModel {
  const WorkoutSetLogModel._();

  static WorkoutSetLog fromJson(Map<String, dynamic> json) {
    return WorkoutSetLog(
      id: json['id'] as String? ?? '',
      sessionId: json['session_id'] as String? ?? '',
      exerciseId: json['exercise_id'] as String? ?? '',
      setNumber: (json['set_number'] as num?)?.toInt() ?? 1,
      reps: (json['reps'] as num?)?.toInt() ?? 0,
      weightValue: (json['weight_value'] as num?)?.toDouble() ?? 0,
      weightUnit: WeightUnit.fromApi(json['weight_unit'] as String? ?? 'kg'),
      rpe: (json['rpe'] as num?)?.toDouble(),
      restSeconds: (json['rest_seconds'] as num?)?.toInt(),
      loggedAt:
          DateTime.tryParse(json['logged_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

class WorkoutSessionModel {
  const WorkoutSessionModel._();

  static WorkoutSession fromJson(Map<String, dynamic> json) {
    final rawSets = json['sets'] as List<dynamic>? ?? const [];
    return WorkoutSession(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      routineId: json['routine_id'] as String?,
      title: json['title'] as String? ?? '',
      startedAt:
          DateTime.tryParse(json['started_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
      finishedAt: json['finished_at'] != null
          ? DateTime.tryParse(json['finished_at'] as String)
          : null,
      notes: json['notes'] as String?,
      sets: rawSets
          .whereType<Map<String, dynamic>>()
          .map(WorkoutSetLogModel.fromJson)
          .toList(),
    );
  }
}

class SpinningSessionModel {
  const SpinningSessionModel._();

  static SpinningSession fromJson(Map<String, dynamic> json) {
    return SpinningSession(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 0,
      resistanceLevel: (json['resistance_level'] as num?)?.toInt() ?? 1,
      avgHeartRate: (json['avg_heart_rate'] as num?)?.toInt(),
      caloriesBurned: (json['calories_burned'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String?,
      performedAt:
          DateTime.tryParse(json['performed_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

class DailySpinningSummaryModel {
  const DailySpinningSummaryModel._();

  static DailySpinningSummary fromJson(Map<String, dynamic> json) {
    final rawSessions = json['sessions'] as List<dynamic>? ?? const [];
    return DailySpinningSummary(
      date: json['date'] as String? ?? '',
      totalCaloriesBurned:
          (json['total_calories_burned'] as num?)?.toDouble() ?? 0,
      totalDurationMinutes:
          (json['total_duration_minutes'] as num?)?.toInt() ?? 0,
      sessions: rawSessions
          .whereType<Map<String, dynamic>>()
          .map(SpinningSessionModel.fromJson)
          .toList(),
    );
  }
}
