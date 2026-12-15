import 'package:equatable/equatable.dart';

/// Daily wearable telemetry synced from Android Health Connect.
class HealthDailyMetric extends Equatable {
  const HealthDailyMetric({
    required this.metricDate,
    required this.steps,
    required this.activeCalories,
    this.avgHeartRate,
    this.sleepMinutes,
    this.sourceApp = 'health_connect',
    this.syncedAt,
  });

  final String metricDate;
  final int steps;
  final double activeCalories;
  final int? avgHeartRate;
  final int? sleepMinutes;
  final String sourceApp;
  final DateTime? syncedAt;

  @override
  List<Object?> get props => <Object?>[
        metricDate,
        steps,
        activeCalories,
        avgHeartRate,
        sleepMinutes,
        sourceApp,
        syncedAt,
      ];
}
