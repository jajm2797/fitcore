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

/// Data transfer model for [CalendarDaySummary].
class CalendarDaySummaryModel {
  const CalendarDaySummaryModel({
    required this.date,
    required this.caloriesConsumed,
    required this.caloriesTarget,
    required this.waterMl,
    required this.mealCount,
    required this.status,
  });

  final String date;
  final double caloriesConsumed;
  final double caloriesTarget;
  final int waterMl;
  final int mealCount;
  final String status;

  factory CalendarDaySummaryModel.fromJson(Map<String, dynamic> json) {
    return CalendarDaySummaryModel(
      date: (json['date'] as String?) ?? '',
      caloriesConsumed: ((json['calories_consumed'] as num?) ?? 0).toDouble(),
      caloriesTarget: ((json['calories_target'] as num?) ?? 0).toDouble(),
      waterMl: ((json['water_ml'] as num?) ?? 0).toInt(),
      mealCount: ((json['meal_count'] as num?) ?? 0).toInt(),
      status: (json['status'] as String?) ?? 'empty',
    );
  }

  CalendarDaySummary toEntity() => CalendarDaySummary(
        date: date,
        caloriesConsumed: caloriesConsumed,
        caloriesTarget: caloriesTarget,
        waterMl: waterMl,
        mealCount: mealCount,
        status: CalendarDayStatus.fromApi(status),
      );
}

/// Data transfer model for [CalendarRangeSummary].
class CalendarRangeSummaryModel {
  const CalendarRangeSummaryModel({
    required this.startDate,
    required this.endDate,
    required this.days,
  });

  final String startDate;
  final String endDate;
  final List<CalendarDaySummaryModel> days;

  factory CalendarRangeSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawDays = (json['days'] as List<dynamic>?) ?? const [];
    return CalendarRangeSummaryModel(
      startDate: (json['start_date'] as String?) ?? '',
      endDate: (json['end_date'] as String?) ?? '',
      days: rawDays
          .whereType<Map<String, dynamic>>()
          .map(CalendarDaySummaryModel.fromJson)
          .toList(growable: false),
    );
  }

  CalendarRangeSummary toEntity() => CalendarRangeSummary(
        startDate: startDate,
        endDate: endDate,
        days: days.map((e) => e.toEntity()).toList(growable: false),
      );
}

/// Data transfer model for [MilestonesReport].
class MilestonesReportModel {
  const MilestonesReportModel({
    required this.currentStreak,
    required this.longestStreak,
    required this.unlockedCount,
    required this.totalCount,
    required this.weekDays,
    required this.badges,
  });

  final int currentStreak;
  final int longestStreak;
  final int unlockedCount;
  final int totalCount;
  final List<bool> weekDays;
  final List<MilestoneBadge> badges;

  factory MilestonesReportModel.fromJson(Map<String, dynamic> json) {
    final rawWeek = (json['week_days'] as List<dynamic>?) ?? const [];
    final rawBadges = (json['badges'] as List<dynamic>?) ?? const [];
    return MilestonesReportModel(
      currentStreak: ((json['current_streak'] as num?) ?? 0).toInt(),
      longestStreak: ((json['longest_streak'] as num?) ?? 0).toInt(),
      unlockedCount: ((json['unlocked_count'] as num?) ?? 0).toInt(),
      totalCount: ((json['total_count'] as num?) ?? 0).toInt(),
      weekDays: rawWeek.map((e) => e == true).toList(growable: false),
      badges: rawBadges
          .whereType<Map<String, dynamic>>()
          .map(
            (b) => MilestoneBadge(
              id: (b['id'] as String?) ?? '',
              title: (b['title'] as String?) ?? '',
              description: (b['description'] as String?) ?? '',
              category: (b['category'] as String?) ?? '',
              target: ((b['target'] as num?) ?? 0).toInt(),
              progress: ((b['progress'] as num?) ?? 0).toInt(),
              unlocked: (b['unlocked'] as bool?) ?? false,
            ),
          )
          .toList(growable: false),
    );
  }

  MilestonesReport toEntity() => MilestonesReport(
        currentStreak: currentStreak,
        longestStreak: longestStreak,
        unlockedCount: unlockedCount,
        totalCount: totalCount,
        weekDays: weekDays,
        badges: badges,
      );
}

/// Data transfer model for [ProgressPhoto].
class ProgressPhotoModel {
  const ProgressPhotoModel({
    required this.id,
    required this.userId,
    required this.fileName,
    required this.category,
    this.weightKgSnapshot,
    required this.takenAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String fileName;
  final String category;
  final double? weightKgSnapshot;
  final DateTime takenAt;
  final DateTime createdAt;

  factory ProgressPhotoModel.fromJson(Map<String, dynamic> json) {
    return ProgressPhotoModel(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      fileName: (json['file_name'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'front',
      weightKgSnapshot: (json['weight_kg_snapshot'] as num?)?.toDouble(),
      takenAt: DateTime.tryParse(json['taken_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  ProgressPhoto toEntity() => ProgressPhoto(
        id: id,
        userId: userId,
        fileName: fileName,
        category: ProgressPhotoCategory.fromApi(category),
        weightKgSnapshot: weightKgSnapshot,
        takenAt: takenAt,
        createdAt: createdAt,
      );
}
