import '../../domain/entities/health_daily_metric.dart';

/// JSON data transfer model for `/api/v1/health/daily`.
class HealthDailyMetricModel {
  const HealthDailyMetricModel({
    required this.metricDate,
    required this.steps,
    required this.activeCalories,
    this.avgHeartRate,
    this.sleepMinutes,
    this.sourceApp = 'health_connect',
    this.syncedAt,
  });

  factory HealthDailyMetricModel.fromJson(Map<String, dynamic> json) {
    return HealthDailyMetricModel(
      metricDate: json['metric_date'] as String? ?? '',
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      activeCalories: (json['active_calories'] as num?)?.toDouble() ?? 0,
      avgHeartRate: (json['avg_heart_rate'] as num?)?.toInt(),
      sleepMinutes: (json['sleep_minutes'] as num?)?.toInt(),
      sourceApp: json['source_app'] as String? ?? 'health_connect',
      syncedAt: json['synced_at'] != null
          ? DateTime.tryParse(json['synced_at'] as String)
          : null,
    );
  }

  factory HealthDailyMetricModel.fromEntity(HealthDailyMetric entity) {
    return HealthDailyMetricModel(
      metricDate: entity.metricDate,
      steps: entity.steps,
      activeCalories: entity.activeCalories,
      avgHeartRate: entity.avgHeartRate,
      sleepMinutes: entity.sleepMinutes,
      sourceApp: entity.sourceApp,
      syncedAt: entity.syncedAt,
    );
  }

  final String metricDate;
  final int steps;
  final double activeCalories;
  final int? avgHeartRate;
  final int? sleepMinutes;
  final String sourceApp;
  final DateTime? syncedAt;

  Map<String, dynamic> toUpsertJson() {
    return <String, dynamic>{
      'metric_date': metricDate,
      'steps': steps,
      'active_calories': activeCalories,
      'avg_heart_rate': avgHeartRate,
      'sleep_minutes': sleepMinutes,
      'source_app': sourceApp,
    };
  }

  HealthDailyMetric toEntity() {
    return HealthDailyMetric(
      metricDate: metricDate,
      steps: steps,
      activeCalories: activeCalories,
      avgHeartRate: avgHeartRate,
      sleepMinutes: sleepMinutes,
      sourceApp: sourceApp,
      syncedAt: syncedAt,
    );
  }
}
