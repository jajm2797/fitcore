import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../entities/health_daily_metric.dart';
import '../repositories/health_metrics_repository.dart';
import '../services/health_connect_gateway.dart';

/// Outcome of a full Health Connect read + backend upsert synchronization.
class SyncHealthConnectOutcome {
  const SyncHealthConnectOutcome({
    required this.readStatus,
    this.metric,
    this.failure,
  });

  final HealthConnectReadStatus readStatus;
  final HealthDailyMetric? metric;
  final Failure? failure;
}

/// Reads today's wearable data from Health Connect and idempotently syncs it to FitCore.
class SyncHealthConnectUseCase {
  SyncHealthConnectUseCase({
    required HealthConnectGateway gateway,
    required HealthMetricsRepository repository,
    required TimezoneProvider timezoneProvider,
  })  : _gateway = gateway,
        _repository = repository,
        _timezoneProvider = timezoneProvider;

  final HealthConnectGateway _gateway;
  final HealthMetricsRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<SyncHealthConnectOutcome> call(DateTime localDate) async {
    final readResult = await _gateway.readDailyMetric(localDate);
    if (readResult.status != HealthConnectReadStatus.success ||
        readResult.metric == null) {
      return SyncHealthConnectOutcome(
        readStatus: readResult.status,
        failure: readResult.message != null
            ? ServerFailure(readResult.message!)
            : null,
      );
    }

    final tz = await _timezoneProvider.getLocalTimezone();
    final saved = await _repository.upsertDailyMetric(
      readResult.metric!,
      timezone: tz,
    );
    return saved.fold(
      (failure) => SyncHealthConnectOutcome(
        readStatus: HealthConnectReadStatus.error,
        failure: failure,
      ),
      (metric) => SyncHealthConnectOutcome(
        readStatus: HealthConnectReadStatus.success,
        metric: metric,
      ),
    );
  }
}

/// Fetches already-synced daily wearable metrics from the FitCore backend.
class GetDailyHealthMetricUseCase {
  GetDailyHealthMetricUseCase({
    required HealthMetricsRepository repository,
    required TimezoneProvider timezoneProvider,
  })  : _repository = repository,
        _timezoneProvider = timezoneProvider;

  final HealthMetricsRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, HealthDailyMetric?>> call(DateTime localDate) async {
    final tz = await _timezoneProvider.getLocalTimezone();
    return _repository.getDailyMetric(localDate, timezone: tz);
  }
}

/// Saves manually entered daily wearable metrics with `source_app: "manual"`.
class SaveManualHealthMetricUseCase {
  SaveManualHealthMetricUseCase({
    required HealthMetricsRepository repository,
    required TimezoneProvider timezoneProvider,
  })  : _repository = repository,
        _timezoneProvider = timezoneProvider;

  final HealthMetricsRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, HealthDailyMetric>> call({
    required DateTime localDate,
    required int steps,
    required double activeCalories,
    int? avgHeartRate,
    int? sleepMinutes,
  }) async {
    final tz = await _timezoneProvider.getLocalTimezone();
    final yyyy = localDate.year.toString().padLeft(4, '0');
    final mm = localDate.month.toString().padLeft(2, '0');
    final dd = localDate.day.toString().padLeft(2, '0');
    final metric = HealthDailyMetric(
      metricDate: '$yyyy-$mm-$dd',
      steps: steps,
      activeCalories: activeCalories,
      avgHeartRate: avgHeartRate,
      sleepMinutes: sleepMinutes,
      sourceApp: 'manual',
    );
    return _repository.upsertDailyMetric(metric, timezone: tz);
  }
}
