import '../entities/health_daily_metric.dart';

/// Outcome of attempting to read daily telemetry from Android Health Connect.
enum HealthConnectReadStatus {
  success,
  unavailable,
  permissionDenied,
  error,
}

/// Typed result returned by [HealthConnectGateway.readDailyMetric].
class HealthConnectReadResult {
  const HealthConnectReadResult._({
    required this.status,
    this.metric,
    this.message,
  });

  const HealthConnectReadResult.success(HealthDailyMetric metric)
      : this._(status: HealthConnectReadStatus.success, metric: metric);

  const HealthConnectReadResult.unavailable([String? message])
      : this._(status: HealthConnectReadStatus.unavailable, message: message);

  const HealthConnectReadResult.permissionDenied([String? message])
      : this._(status: HealthConnectReadStatus.permissionDenied, message: message);

  const HealthConnectReadResult.error([String? message])
      : this._(status: HealthConnectReadStatus.error, message: message);

  final HealthConnectReadStatus status;
  final HealthDailyMetric? metric;
  final String? message;
}

/// Abstract gateway isolating Android Health Connect platform calls from domain/BLoC.
abstract class HealthConnectGateway {
  /// Reads read-only steps, active calories, heart rate, and sleep for [localDate].
  Future<HealthConnectReadResult> readDailyMetric(DateTime localDate);
}
