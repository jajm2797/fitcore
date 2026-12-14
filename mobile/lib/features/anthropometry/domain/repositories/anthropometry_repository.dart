import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/biometrics_entities.dart';

/// Input parameters for upserting a user's biometric profile and initial weight.
class UpsertBiometricProfileParams extends Equatable {
  const UpsertBiometricProfileParams({
    required this.birthDate,
    required this.biologicalSex,
    required this.heightCm,
    required this.activityLevel,
    required this.goalType,
    required this.initialWeightKg,
    this.bodyFatPct,
    this.waistCm,
  });

  final DateTime birthDate;
  final BiologicalSex biologicalSex;
  final double heightCm;
  final ActivityLevel activityLevel;
  final GoalType goalType;
  final double initialWeightKg;
  final double? bodyFatPct;
  final double? waistCm;

  @override
  List<Object?> get props => [
        birthDate,
        biologicalSex,
        heightCm,
        activityLevel,
        goalType,
        initialWeightKg,
        bodyFatPct,
        waistCm,
      ];
}

/// Input parameters for recording a new weight log entry.
class LogWeightParams extends Equatable {
  const LogWeightParams({
    required this.weightKg,
    this.bodyFatPct,
    this.waistCm,
    this.notes,
    this.recordedAt,
  });

  final double weightKg;
  final double? bodyFatPct;
  final double? waistCm;
  final String? notes;
  final DateTime? recordedAt;

  @override
  List<Object?> get props => [weightKg, bodyFatPct, waistCm, notes, recordedAt];
}

/// Domain repository port for anthropometric profiles, weight logs, and metabolic summaries.
abstract interface class AnthropometryRepository {
  Future<Either<Failure, BiometricSummary>> getBiometricSummary();

  Future<Either<Failure, BiometricSummary>> upsertBiometricProfile(
    UpsertBiometricProfileParams params,
  );

  Future<Either<Failure, WeightLogEntry>> logWeight(LogWeightParams params);

  Future<Either<Failure, List<WeightLogEntry>>> getWeightHistory({
    int limit = 30,
    int offset = 0,
  });
}
