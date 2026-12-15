import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/analytics_entities.dart';

/// Domain repository contract for progress analytics.
abstract interface class AnalyticsRepository {
  Future<Either<Failure, ProgressAnalytics>> getProgress({
    required int days,
    String? tz,
  });

  Future<Either<Failure, WeeklyAdherenceReport>> getWeeklyAdherence({
    String? tz,
  });
}
