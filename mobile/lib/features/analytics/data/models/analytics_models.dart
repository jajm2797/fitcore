import '../../domain/entities/analytics_entities.dart';

/// Data transfer model for [WeightTrendPoint].
class WeightTrendPointModel {
  const WeightTrendPointModel({
    required this.date,
    required this.weightKg,
    this.bmi,
    required this.recordedAt,
  });

  final String date;
  final double weightKg;
  final double? bmi;
  final DateTime recordedAt;

  factory WeightTrendPointModel.fromJson(Map<String, dynamic> json) {
    return WeightTrendPointModel(
      date: json['date'] as String,
      weightKg: (json['weight_kg'] as num).toDouble(),
      bmi: (json['bmi'] as num?)?.toDouble(),
      recordedAt: DateTime.parse(json['recorded_at'] as String),
    );
  }

  WeightTrendPoint toEntity() => WeightTrendPoint(
        date: date,
        weightKg: weightKg,
        bmi: bmi,
        recordedAt: recordedAt,
      );
}

/// Data transfer model for [DailyCalorieAdherencePoint].
class DailyCalorieAdherencePointModel {
  const DailyCalorieAdherencePointModel({
    required this.date,
    required this.caloriesConsumed,
    required this.caloriesBurned,
    required this.caloriesTarget,
  });

  final String date;
  final double caloriesConsumed;
  final double caloriesBurned;
  final double caloriesTarget;

  factory DailyCalorieAdherencePointModel.fromJson(Map<String, dynamic> json) {
    return DailyCalorieAdherencePointModel(
      date: json['date'] as String,
      caloriesConsumed: ((json['calories_consumed'] as num?) ?? 0).toDouble(),
      caloriesBurned: ((json['calories_burned'] as num?) ?? 0).toDouble(),
      caloriesTarget: ((json['calories_target'] as num?) ?? 0).toDouble(),
    );
  }

  DailyCalorieAdherencePoint toEntity() => DailyCalorieAdherencePoint(
        date: date,
        caloriesConsumed: caloriesConsumed,
        caloriesBurned: caloriesBurned,
        caloriesTarget: caloriesTarget,
      );
}

/// Data transfer model for [ProgressAnalytics].
class ProgressAnalyticsModel {
  const ProgressAnalyticsModel({
    required this.days,
    required this.timezone,
    required this.weightTrend,
    required this.calorieSeries,
  });

  final int days;
  final String timezone;
  final List<WeightTrendPointModel> weightTrend;
  final List<DailyCalorieAdherencePointModel> calorieSeries;

  factory ProgressAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final rawWeights = (json['weight_trend'] as List<dynamic>?) ?? const [];
    final rawCalories = (json['calorie_series'] as List<dynamic>?) ?? const [];
    return ProgressAnalyticsModel(
      days: ((json['days'] as num?) ?? 30).toInt(),
      timezone: (json['timezone'] as String?) ?? 'UTC',
      weightTrend: rawWeights
          .whereType<Map<String, dynamic>>()
          .map(WeightTrendPointModel.fromJson)
          .toList(growable: false),
      calorieSeries: rawCalories
          .whereType<Map<String, dynamic>>()
          .map(DailyCalorieAdherencePointModel.fromJson)
          .toList(growable: false),
    );
  }

  ProgressAnalytics toEntity() => ProgressAnalytics(
        days: days,
        timezone: timezone,
        weightTrend:
            weightTrend.map((e) => e.toEntity()).toList(growable: false),
        calorieSeries:
            calorieSeries.map((e) => e.toEntity()).toList(growable: false),
      );
}
