import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/hydration_log.dart';

/// Domain repository contract for hydration logging.
abstract interface class HydrationRepository {
  Future<Either<Failure, HydrationLog>> logWater({required int amountMl});
}
