import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/hydration_log.dart';
import '../repositories/hydration_repository.dart';

/// Use case that records water intake in milliliters.
class LogWaterUseCase {
  const LogWaterUseCase(this._repository);

  final HydrationRepository _repository;

  Future<Either<Failure, HydrationLog>> call({required int amountMl}) {
    if (amountMl < 1 || amountMl > 5000) {
      return Future.value(
        const Left(ValidationFailure('Ingresa una cantidad entre 1 y 5000 ml.')),
      );
    }
    return _repository.logWater(amountMl: amountMl);
  }
}
