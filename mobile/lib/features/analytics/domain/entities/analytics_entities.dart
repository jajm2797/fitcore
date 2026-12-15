import 'package:equatable/equatable.dart';

/// Supported time windows for progress analytics charts.
enum AnalyticsRange {
  d7(7, '7D'),
  d14(14, '14D'),
  d30(30, '30D'),
  d90(90, '90D');

  const AnalyticsRange(this.days, this.label);

  final int days;
  final String label;
}

/// Single body weight and optional BMI point in a progress trend series.
class WeightTrendPoint extends Equatable {
  const WeightTrendPoint({
    required this.date,
    required this.weightKg,
    this.bmi,
    required this.recordedAt,
  });

  final String date;
  final double weightKg;
  final double? bmi;
  final DateTime recordedAt;

  @override
  List<Object?> get props => [date, weightKg, bmi, recordedAt];
}

/// Daily consumed vs burned vs target calories for a local calendar date.
class DailyCalorieAdherencePoint extends Equatable {
  const DailyCalorieAdherencePoint({
    required this.date,
    required this.caloriesConsumed,
    required this.caloriesBurned,
    required this.caloriesTarget,
  });

  final String date;
  final double caloriesConsumed;
  final double caloriesBurned;
  final double caloriesTarget;

  @override
  List<Object?> get props => [
        date,
        caloriesConsumed,
        caloriesBurned,
        caloriesTarget,
      ];
}

/// Aggregated progress analytics returned by the backend.
class ProgressAnalytics extends Equatable {
  const ProgressAnalytics({
    required this.days,
    required this.timezone,
    required this.weightTrend,
    required this.calorieSeries,
  });

  const ProgressAnalytics.empty({
    this.days = 30,
    this.timezone = 'UTC',
  })  : weightTrend = const [],
        calorieSeries = const [];

  final int days;
  final String timezone;
  final List<WeightTrendPoint> weightTrend;
  final List<DailyCalorieAdherencePoint> calorieSeries;

  @override
  List<Object?> get props => [days, timezone, weightTrend, calorieSeries];
}
