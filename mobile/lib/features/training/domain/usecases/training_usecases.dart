import '../../../../core/utils/timezone_provider.dart';
import '../entities/training_entities.dart';
import '../repositories/training_repository.dart';

class SearchExercisesUseCase {
  const SearchExercisesUseCase(this._repository);

  final TrainingRepository _repository;

  Future<List<ExerciseItem>> call({
    MuscleGroup? muscleGroup,
    String query = '',
    int limit = 50,
  }) {
    return _repository.searchExercises(
      muscleGroup: muscleGroup,
      query: query,
      limit: limit,
    );
  }
}

class CreateExerciseUseCase {
  const CreateExerciseUseCase(this._repository);

  final TrainingRepository _repository;

  Future<ExerciseItem> call({
    required String name,
    required MuscleGroup muscleGroup,
    String? instructions,
    String? visualCue,
  }) {
    return _repository.createExercise(
      name: name,
      muscleGroup: muscleGroup,
      instructions: instructions,
      visualCue: visualCue,
    );
  }
}

class ListWeeklyRoutinesUseCase {
  const ListWeeklyRoutinesUseCase(this._repository);

  final TrainingRepository _repository;

  Future<List<WeeklyRoutineDay>> call() => _repository.listWeeklyRoutines();
}

class UpsertRoutineDayUseCase {
  const UpsertRoutineDayUseCase(this._repository);

  final TrainingRepository _repository;

  Future<WeeklyRoutineDay> call({
    required int weekday,
    required String title,
    required bool includeDailySpinning,
    required List<RoutineExerciseSlotInput> exercises,
  }) {
    return _repository.upsertRoutineDay(
      weekday: weekday,
      title: title,
      includeDailySpinning: includeDailySpinning,
      exercises: exercises,
    );
  }
}

class StartWorkoutSessionUseCase {
  const StartWorkoutSessionUseCase(this._repository);

  final TrainingRepository _repository;

  Future<WorkoutSession> call({
    String? routineId,
    required String title,
    String? notes,
  }) {
    return _repository.startWorkoutSession(
      routineId: routineId,
      title: title,
      notes: notes,
    );
  }
}

class LogWorkoutSetUseCase {
  const LogWorkoutSetUseCase(this._repository);

  final TrainingRepository _repository;

  Future<WorkoutSetLog> call({
    required String sessionId,
    required String exerciseId,
    required int setNumber,
    required int reps,
    required double weightValue,
    required WeightUnit weightUnit,
    double? rpe,
    int? restSeconds,
  }) {
    return _repository.logWorkoutSet(
      sessionId: sessionId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      reps: reps,
      weightValue: weightValue,
      weightUnit: weightUnit,
      rpe: rpe,
      restSeconds: restSeconds,
    );
  }
}

class FinishWorkoutSessionUseCase {
  const FinishWorkoutSessionUseCase(this._repository);

  final TrainingRepository _repository;

  Future<WorkoutSession> call({
    required String sessionId,
    String? notes,
  }) {
    return _repository.finishWorkoutSession(
      sessionId: sessionId,
      notes: notes,
    );
  }
}

class GetExerciseHistoryUseCase {
  const GetExerciseHistoryUseCase(this._repository);

  final TrainingRepository _repository;

  Future<List<WorkoutSetLog>> call({
    required String exerciseId,
    int limit = 10,
  }) {
    return _repository.getExerciseHistory(
      exerciseId: exerciseId,
      limit: limit,
    );
  }
}

class LogSpinningUseCase {
  const LogSpinningUseCase(this._repository);

  final TrainingRepository _repository;

  Future<SpinningSession> call({
    required int durationMinutes,
    required int resistanceLevel,
    int? avgHeartRate,
    String? notes,
  }) {
    return _repository.logSpinning(
      durationMinutes: durationMinutes,
      resistanceLevel: resistanceLevel,
      avgHeartRate: avgHeartRate,
      notes: notes,
    );
  }
}

class GetDailySpinningUseCase {
  const GetDailySpinningUseCase(this._repository, this._timezoneProvider);

  final TrainingRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<DailySpinningSummary> call({DateTime? date}) async {
    final now = date ?? DateTime.now();
    final dateStr =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final tz = await _timezoneProvider.getLocalTimezone();
    return _repository.getDailySpinning(date: dateStr, timezone: tz);
  }
}
