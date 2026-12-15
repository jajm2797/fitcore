import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Supported anatomical muscle groups in the FitCore exercise catalog.
enum MuscleGroup {
  chest('chest', 'Pecho'),
  back('back', 'Espalda'),
  biceps('biceps', 'Bíceps'),
  triceps('triceps', 'Tríceps'),
  shoulders('shoulders', 'Hombros'),
  traps('traps', 'Trapecio'),
  core('core', 'Core'),
  quads('quads', 'Cuádriceps'),
  hamstrings('hamstrings', 'Femoral');

  const MuscleGroup(this.apiValue, this.labelEs);

  final String apiValue;
  final String labelEs;

  static MuscleGroup fromApi(String raw) {
    return MuscleGroup.values.firstWhere(
      (g) => g.apiValue == raw,
      orElse: () => MuscleGroup.chest,
    );
  }
}

/// Supported load units for strength training sets.
enum WeightUnit {
  kg('kg', 'kg'),
  lb('lb', 'lb');

  const WeightUnit(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static WeightUnit fromApi(String raw) {
    return WeightUnit.values.firstWhere(
      (u) => u.apiValue == raw,
      orElse: () => WeightUnit.kg,
    );
  }
}

const double _poundsPerKilogram = 2.20462262185;

/// Converts a resistance weight value between [WeightUnit.kg] and [WeightUnit.lb],
/// rounded to 2 decimal places.
double convertWeight(double value, WeightUnit from, WeightUnit to) {
  if (value < 0) {
    throw ArgumentError.value(value, 'value', 'Weight must be >= 0');
  }
  if (from == to) {
    return (value * 100).roundToDouble() / 100;
  }
  final converted = from == WeightUnit.kg
      ? value * _poundsPerKilogram
      : value / _poundsPerKilogram;
  return (converted * 100).roundToDouble() / 100;
}

/// Estimates spinning calories burned for live UI preview, matching backend logic.
double estimateSpinningCaloriesPreview({
  required double weightKg,
  required int durationMinutes,
  required int resistanceLevel,
  int? avgHeartRate,
}) {
  final effectiveWeight = weightKg > 0 ? weightKg : 70.0;
  if (durationMinutes <= 0) return 0;
  final level = resistanceLevel.clamp(1, 10);
  var met = 4.0 + (level - 1) * 0.85;
  if (avgHeartRate != null && avgHeartRate >= 40 && avgHeartRate <= 230) {
    final hrFactor = (avgHeartRate / 135.0).clamp(0.80, 1.30);
    met = met * 0.70 + (met * hrFactor) * 0.30;
  }
  final calories = math.min(
    4000.0,
    met * effectiveWeight * (durationMinutes / 60.0),
  );
  return (calories * 10).roundToDouble() / 10;
}

/// Catalog or user-created exercise.
class ExerciseItem extends Equatable {
  const ExerciseItem({
    required this.id,
    this.userId,
    required this.name,
    required this.muscleGroup,
    this.instructions,
    this.visualCue,
  });

  final String id;
  final String? userId;
  final String name;
  final MuscleGroup muscleGroup;
  final String? instructions;
  final String? visualCue;

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        muscleGroup,
        instructions,
        visualCue,
      ];
}

/// Exercise slot configured inside a weekly routine day.
class RoutineExerciseSlot extends Equatable {
  const RoutineExerciseSlot({
    this.id = '',
    required this.exerciseId,
    this.exercise,
    required this.sortOrder,
    required this.targetSets,
    required this.targetReps,
    required this.restSeconds,
  });

  final String id;
  final String exerciseId;
  final ExerciseItem? exercise;
  final int sortOrder;
  final int targetSets;
  final String targetReps;
  final int restSeconds;

  @override
  List<Object?> get props => [
        id,
        exerciseId,
        exercise,
        sortOrder,
        targetSets,
        targetReps,
        restSeconds,
      ];
}

/// Input payload for replacing a routine day's exercise slots.
class RoutineExerciseSlotInput extends Equatable {
  const RoutineExerciseSlotInput({
    required this.exerciseId,
    required this.sortOrder,
    required this.targetSets,
    required this.targetReps,
    required this.restSeconds,
  });

  final String exerciseId;
  final int sortOrder;
  final int targetSets;
  final String targetReps;
  final int restSeconds;

  @override
  List<Object?> get props => [
        exerciseId,
        sortOrder,
        targetSets,
        targetReps,
        restSeconds,
      ];
}

/// Planned routine for a specific weekday (1 = Monday .. 7 = Sunday).
class WeeklyRoutineDay extends Equatable {
  const WeeklyRoutineDay({
    required this.id,
    required this.userId,
    required this.weekday,
    required this.title,
    required this.includeDailySpinning,
    required this.updatedAt,
    required this.exercises,
  });

  final String id;
  final String userId;
  final int weekday;
  final String title;
  final bool includeDailySpinning;
  final DateTime updatedAt;
  final List<RoutineExerciseSlot> exercises;

  @override
  List<Object?> get props => [
        id,
        userId,
        weekday,
        title,
        includeDailySpinning,
        updatedAt,
        exercises,
      ];
}

/// Logged resistance set inside a workout session.
class WorkoutSetLog extends Equatable {
  const WorkoutSetLog({
    required this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.setNumber,
    required this.reps,
    required this.weightValue,
    required this.weightUnit,
    this.rpe,
    this.restSeconds,
    required this.loggedAt,
  });

  final String id;
  final String sessionId;
  final String exerciseId;
  final int setNumber;
  final int reps;
  final double weightValue;
  final WeightUnit weightUnit;
  final double? rpe;
  final int? restSeconds;
  final DateTime loggedAt;

  @override
  List<Object?> get props => [
        id,
        sessionId,
        exerciseId,
        setNumber,
        reps,
        weightValue,
        weightUnit,
        rpe,
        restSeconds,
        loggedAt,
      ];
}

/// Active or completed strength training session.
class WorkoutSession extends Equatable {
  const WorkoutSession({
    required this.id,
    required this.userId,
    this.routineId,
    required this.title,
    required this.startedAt,
    this.finishedAt,
    this.notes,
    required this.sets,
  });

  final String id;
  final String userId;
  final String? routineId;
  final String title;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final String? notes;
  final List<WorkoutSetLog> sets;

  @override
  List<Object?> get props => [
        id,
        userId,
        routineId,
        title,
        startedAt,
        finishedAt,
        notes,
        sets,
      ];
}

/// Logged spinning cardio session.
class SpinningSession extends Equatable {
  const SpinningSession({
    required this.id,
    required this.userId,
    required this.durationMinutes,
    required this.resistanceLevel,
    this.avgHeartRate,
    required this.caloriesBurned,
    this.notes,
    required this.performedAt,
  });

  final String id;
  final String userId;
  final int durationMinutes;
  final int resistanceLevel;
  final int? avgHeartRate;
  final double caloriesBurned;
  final String? notes;
  final DateTime performedAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        durationMinutes,
        resistanceLevel,
        avgHeartRate,
        caloriesBurned,
        notes,
        performedAt,
      ];
}

/// Daily spinning aggregation for a single local date.
class DailySpinningSummary extends Equatable {
  const DailySpinningSummary({
    required this.date,
    required this.totalCaloriesBurned,
    required this.totalDurationMinutes,
    required this.sessions,
  });

  const DailySpinningSummary.empty({this.date = ''})
      : totalCaloriesBurned = 0,
        totalDurationMinutes = 0,
        sessions = const [];

  final String date;
  final double totalCaloriesBurned;
  final int totalDurationMinutes;
  final List<SpinningSession> sessions;

  @override
  List<Object?> get props => [
        date,
        totalCaloriesBurned,
        totalDurationMinutes,
        sessions,
      ];
}
