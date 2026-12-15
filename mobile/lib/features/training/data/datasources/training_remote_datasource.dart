import 'package:dio/dio.dart';

import '../../domain/entities/training_entities.dart';
import '../models/training_models.dart';

abstract interface class TrainingRemoteDataSource {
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

class DioTrainingRemoteDataSource implements TrainingRemoteDataSource {
  const DioTrainingRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<ExerciseItem>> searchExercises({
    MuscleGroup? muscleGroup,
    String query = '',
    int limit = 50,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/exercises',
      queryParameters: <String, dynamic>{
        if (muscleGroup != null) 'muscle_group': muscleGroup.apiValue,
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'limit': limit,
      },
    );
    final raw = response.data?['exercises'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ExerciseItemModel.fromJson)
        .toList();
  }

  @override
  Future<ExerciseItem> createExercise({
    required String name,
    required MuscleGroup muscleGroup,
    String? instructions,
    String? visualCue,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/exercises',
      data: <String, dynamic>{
        'name': name.trim(),
        'muscle_group': muscleGroup.apiValue,
        if (instructions != null && instructions.trim().isNotEmpty)
          'instructions': instructions.trim(),
        if (visualCue != null && visualCue.trim().isNotEmpty)
          'visual_cue': visualCue.trim(),
      },
    );
    return ExerciseItemModel.fromJson(response.data ?? const {});
  }

  @override
  Future<List<WeeklyRoutineDay>> listWeeklyRoutines() async {
    final response = await _dio.get<Map<String, dynamic>>('/routines');
    final raw = response.data?['routines'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(WeeklyRoutineDayModel.fromJson)
        .toList();
  }

  @override
  Future<WeeklyRoutineDay> upsertRoutineDay({
    required int weekday,
    required String title,
    required bool includeDailySpinning,
    required List<RoutineExerciseSlotInput> exercises,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/routines/$weekday',
      data: <String, dynamic>{
        'title': title.trim(),
        'include_daily_spinning': includeDailySpinning,
        'exercises': exercises
            .map(
              (e) => <String, dynamic>{
                'exercise_id': e.exerciseId,
                'sort_order': e.sortOrder,
                'target_sets': e.targetSets,
                'target_reps': e.targetReps,
                'rest_seconds': e.restSeconds,
              },
            )
            .toList(),
      },
    );
    return WeeklyRoutineDayModel.fromJson(response.data ?? const {});
  }

  @override
  Future<WorkoutSession> startWorkoutSession({
    String? routineId,
    required String title,
    String? notes,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/workouts/sessions',
      data: <String, dynamic>{
        if (routineId != null && routineId.isNotEmpty) 'routine_id': routineId,
        'title': title.trim(),
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return WorkoutSessionModel.fromJson(response.data ?? const {});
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
    final response = await _dio.post<Map<String, dynamic>>(
      '/workouts/sessions/$sessionId/sets',
      data: <String, dynamic>{
        'exercise_id': exerciseId,
        'set_number': setNumber,
        'reps': reps,
        'weight_value': weightValue,
        'weight_unit': weightUnit.apiValue,
        'rpe': ?rpe,
        'rest_seconds': ?restSeconds,
      },
    );
    return WorkoutSetLogModel.fromJson(response.data ?? const {});
  }

  @override
  Future<WorkoutSession> finishWorkoutSession({
    required String sessionId,
    String? notes,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/workouts/sessions/$sessionId/finish',
      data: <String, dynamic>{
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return WorkoutSessionModel.fromJson(response.data ?? const {});
  }

  @override
  Future<List<WorkoutSetLog>> getExerciseHistory({
    required String exerciseId,
    int limit = 10,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/exercises/$exerciseId/history',
      queryParameters: <String, dynamic>{'limit': limit},
    );
    final raw = response.data?['sets'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(WorkoutSetLogModel.fromJson)
        .toList();
  }

  @override
  Future<SpinningSession> logSpinning({
    required int durationMinutes,
    required int resistanceLevel,
    int? avgHeartRate,
    String? notes,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/cardio/spinning',
      data: <String, dynamic>{
        'duration_minutes': durationMinutes,
        'resistance_level': resistanceLevel,
        'avg_heart_rate': ?avgHeartRate,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return SpinningSessionModel.fromJson(response.data ?? const {});
  }

  @override
  Future<DailySpinningSummary> getDailySpinning({
    required String date,
    required String timezone,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/cardio/spinning/daily',
      queryParameters: <String, dynamic>{
        'date': date,
        'tz': timezone,
      },
    );
    return DailySpinningSummaryModel.fromJson(response.data ?? const {});
  }
}
