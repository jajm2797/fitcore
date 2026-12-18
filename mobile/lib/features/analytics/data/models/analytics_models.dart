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

/// Data transfer model for [WeeklyAdherenceReport].
class WeeklyAdherenceReportModel {
  const WeeklyAdherenceReportModel({
    required this.timezone,
    required this.startDate,
    required this.endDate,
    required this.calorieAdherencePct,
    required this.hydrationAdherencePct,
    required this.trainingSessionsCompleted,
    required this.trainingSessionsPlanned,
    required this.trainingAdherencePct,
    this.streakDays = 0,
    required this.wearableSummary,
    required this.plateau,
    this.calorieAdvisory,
  });

  final String timezone;
  final String startDate;
  final String endDate;
  final double calorieAdherencePct;
  final double hydrationAdherencePct;
  final int trainingSessionsCompleted;
  final int trainingSessionsPlanned;
  final double trainingAdherencePct;
  final int streakDays;
  final WearableWeeklySummary wearableSummary;
  final PlateauAlert plateau;
  final CalorieAdvisory? calorieAdvisory;

  factory WeeklyAdherenceReportModel.fromJson(Map<String, dynamic> json) {
    final rawWearable =
        (json['wearable_summary'] as Map<String, dynamic>?) ?? const {};
    final rawPlateau = (json['plateau'] as Map<String, dynamic>?) ?? const {};
    final rawAdvisory = json['calorie_advisory'] as Map<String, dynamic>?;
    return WeeklyAdherenceReportModel(
      timezone: (json['timezone'] as String?) ?? 'UTC',
      startDate: (json['start_date'] as String?) ?? '',
      endDate: (json['end_date'] as String?) ?? '',
      calorieAdherencePct:
          ((json['calorie_adherence_pct'] as num?) ?? 0).toDouble(),
      hydrationAdherencePct:
          ((json['hydration_adherence_pct'] as num?) ?? 0).toDouble(),
      trainingSessionsCompleted:
          ((json['training_sessions_completed'] as num?) ?? 0).toInt(),
      trainingSessionsPlanned:
          ((json['training_sessions_planned'] as num?) ?? 0).toInt(),
      trainingAdherencePct:
          ((json['training_adherence_pct'] as num?) ?? 0).toDouble(),
      streakDays: ((json['streak_days'] as num?) ?? 0).toInt(),
      wearableSummary: WearableWeeklySummary(
        daysSynced: ((rawWearable['days_synced'] as num?) ?? 0).toInt(),
        avgSteps: ((rawWearable['avg_steps'] as num?) ?? 0).toInt(),
        avgActiveCalories:
            ((rawWearable['avg_active_calories'] as num?) ?? 0).toDouble(),
        avgHeartRate: (rawWearable['avg_heart_rate'] as num?)?.toInt(),
        avgSleepMinutes: (rawWearable['avg_sleep_minutes'] as num?)?.toInt(),
      ),
      plateau: PlateauAlert(
        triggered: (rawPlateau['triggered'] as bool?) ?? false,
        status: (rawPlateau['status'] as String?) ?? 'insufficient_data',
        weightDeltaKg: (rawPlateau['weight_delta_kg'] as num?)?.toDouble(),
        recentAvgWeightKg:
            (rawPlateau['recent_avg_weight_kg'] as num?)?.toDouble(),
        priorAvgWeightKg:
            (rawPlateau['prior_avg_weight_kg'] as num?)?.toDouble(),
        calorieAdherencePct:
            ((rawPlateau['calorie_adherence_pct'] as num?) ?? 0).toDouble(),
        messageKey: (rawPlateau['message_key'] as String?) ??
            'insufficient_weight_history',
      ),
      calorieAdvisory: rawAdvisory == null
          ? null
          : CalorieAdvisory(
              shouldReview: (rawAdvisory['should_review'] as bool?) ?? false,
              reason: (rawAdvisory['reason'] as String?) ?? '',
              weeklyRateKg:
                  (rawAdvisory['weekly_rate_kg'] as num?)?.toDouble(),
              suggestedDeltaKcal:
                  (rawAdvisory['suggested_delta_kcal'] as num?)?.toInt(),
              messageKey: (rawAdvisory['message_key'] as String?) ?? '',
            ),
    );
  }

  WeeklyAdherenceReport toEntity() => WeeklyAdherenceReport(
        timezone: timezone,
        startDate: startDate,
        endDate: endDate,
        calorieAdherencePct: calorieAdherencePct,
        hydrationAdherencePct: hydrationAdherencePct,
        trainingSessionsCompleted: trainingSessionsCompleted,
        trainingSessionsPlanned: trainingSessionsPlanned,
        trainingAdherencePct: trainingAdherencePct,
        streakDays: streakDays,
        wearableSummary: wearableSummary,
        plateau: plateau,
        calorieAdvisory: calorieAdvisory,
      );
}
