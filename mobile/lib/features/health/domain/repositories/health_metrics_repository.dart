import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/health_daily_metric.dart';

/// Persistence contract for syncing and reading daily wearable metrics.
abstract class HealthMetricsRepository {
  Future<Either<Failure, HealthDailyMetric>> upsertDailyMetric(
    HealthDailyMetric metric, {
    required String timezone,
  });

  Future<Either<Failure, HealthDailyMetric?>> getDailyMetric(
    DateTime localDate, {
    required String timezone,
  });
}
