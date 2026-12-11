import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/biometrics_entities.dart';
import '../repositories/anthropometry_repository.dart';

/// Fetches the authenticated user's biometric profile and calculated metabolic targets.
class GetBiometricSummaryUseCase {
  const GetBiometricSummaryUseCase(this._repository);

  final AnthropometryRepository _repository;

  Future<Either<Failure, BiometricSummary>> call() =>
      _repository.getBiometricSummary();
}

/// Creates or updates the user's biometric profile along with an initial weight log.
class UpsertBiometricProfileUseCase {
  const UpsertBiometricProfileUseCase(this._repository);

  final AnthropometryRepository _repository;

  Future<Either<Failure, BiometricSummary>> call(
    UpsertBiometricProfileParams params,
  ) =>
      _repository.upsertBiometricProfile(params);
}

/// Logs a new weight and optional body-fat/waist entry.
class LogWeightUseCase {
  const LogWeightUseCase(this._repository);

  final AnthropometryRepository _repository;

  Future<Either<Failure, WeightLogEntry>> call(LogWeightParams params) =>
      _repository.logWeight(params);
}

/// Lists historical weight entries ordered from newest to oldest.
class GetWeightHistoryUseCase {
  const GetWeightHistoryUseCase(this._repository);

  final AnthropometryRepository _repository;

  Future<Either<Failure, List<WeightLogEntry>>> call({
    int limit = 30,
    int offset = 0,
  }) =>
      _repository.getWeightHistory(limit: limit, offset: offset);
}
