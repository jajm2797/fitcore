import 'package:dio/dio.dart';

import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/entities/training_entities.dart';
import '../../domain/repositories/training_repository.dart';
import '../datasources/training_remote_datasource.dart';

class TrainingRepositoryImpl implements TrainingRepository {
  const TrainingRepositoryImpl(this._remoteDataSource);

  final TrainingRemoteDataSource _remoteDataSource;

  @override
  Future<List<ExerciseItem>> searchExercises({
    MuscleGroup? muscleGroup,
    String query = '',
    int limit = 50,
  }) async {
    try {
      return await _remoteDataSource.searchExercises(
        muscleGroup: muscleGroup,
        query: query,
        limit: limit,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<ExerciseItem> createExercise({
    required String name,
    required MuscleGroup muscleGroup,
    String? instructions,
    String? visualCue,
  }) async {
    try {
      return await _remoteDataSource.createExercise(
        name: name,
        muscleGroup: muscleGroup,
        instructions: instructions,
        visualCue: visualCue,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<WeeklyRoutineDay>> listWeeklyRoutines() async {
    try {
      return await _remoteDataSource.listWeeklyRoutines();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WeeklyRoutineDay> upsertRoutineDay({
    required int weekday,
    required String title,
    required bool includeDailySpinning,
    required List<RoutineExerciseSlotInput> exercises,
  }) async {
    try {
      return await _remoteDataSource.upsertRoutineDay(
        weekday: weekday,
        title: title,
        includeDailySpinning: includeDailySpinning,
        exercises: exercises,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WorkoutSession> startWorkoutSession({
    String? routineId,
    required String title,
    String? notes,
  }) async {
    try {
      return await _remoteDataSource.startWorkoutSession(
        routineId: routineId,
        title: title,
        notes: notes,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WorkoutSetLog> logWorkoutSet({
    required String sessionId,
    required String exerciseId,
    required int setNumber,
    required int reps,
    required double weightValue,
    required WeightUnit weightUnit,
    double? rpe,
    int? restSeconds,
  }) async {
    try {
      return await _remoteDataSource.logWorkoutSet(
        sessionId: sessionId,
        exerciseId: exerciseId,
        setNumber: setNumber,
        reps: reps,
        weightValue: weightValue,
        weightUnit: weightUnit,
        rpe: rpe,
        restSeconds: restSeconds,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WorkoutSession> finishWorkoutSession({
    required String sessionId,
    String? notes,
  }) async {
    try {
      return await _remoteDataSource.finishWorkoutSession(
        sessionId: sessionId,
        notes: notes,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<WorkoutSetLog>> getExerciseHistory({
    required String exerciseId,
    int limit = 10,
  }) async {
    try {
      return await _remoteDataSource.getExerciseHistory(
        exerciseId: exerciseId,
        limit: limit,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<SpinningSession> logSpinning({
    required int durationMinutes,
    required int resistanceLevel,
    int? avgHeartRate,
    String? notes,
  }) async {
    try {
      return await _remoteDataSource.logSpinning(
        durationMinutes: durationMinutes,
        resistanceLevel: resistanceLevel,
        avgHeartRate: avgHeartRate,
        notes: notes,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<DailySpinningSummary> getDailySpinning({
    required String date,
    required String timezone,
  }) async {
    try {
      return await _remoteDataSource.getDailySpinning(
        date: date,
        timezone: timezone,
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
