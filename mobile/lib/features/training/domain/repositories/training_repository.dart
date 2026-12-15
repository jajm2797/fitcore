import '../entities/training_entities.dart';

/// Domain contract for exercise catalog, weekly routines, live workouts, and spinning.
abstract interface class TrainingRepository {
  Future<List<ExerciseItem>> searchExercises({
    MuscleGroup? muscleGroup,
    String query = '',
    int limit = 50,
  });

  Future<ExerciseItem> createExercise({
    required String name,
    required MuscleGroup muscleGroup,
    String? instructions,
    String? visualCue,
  });

  Future<List<WeeklyRoutineDay>> listWeeklyRoutines();

  Future<WeeklyRoutineDay> upsertRoutineDay({
    required int weekday,
    required String title,
    required bool includeDailySpinning,
    required List<RoutineExerciseSlotInput> exercises,
  });

  Future<WorkoutSession> startWorkoutSession({
    String? routineId,
    required String title,
    String? notes,
  });

  Future<WorkoutSetLog> logWorkoutSet({
    required String sessionId,
    required String exerciseId,
    required int setNumber,
    required int reps,
    required double weightValue,
    required WeightUnit weightUnit,
    double? rpe,
    int? restSeconds,
  });

  Future<WorkoutSession> finishWorkoutSession({
    required String sessionId,
    String? notes,
  });

  Future<List<WorkoutSetLog>> getExerciseHistory({
    required String exerciseId,
    int limit = 10,
  });

  Future<SpinningSession> logSpinning({
    required int durationMinutes,
    required int resistanceLevel,
    int? avgHeartRate,
    String? notes,
  });

  Future<DailySpinningSummary> getDailySpinning({
    required String date,
    required String timezone,
  });
}
