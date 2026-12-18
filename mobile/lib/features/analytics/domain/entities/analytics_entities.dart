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

/// 7-day wearable summary aggregated from synced Health Connect metrics.
class WearableWeeklySummary extends Equatable {
  const WearableWeeklySummary({
    required this.daysSynced,
    required this.avgSteps,
    required this.avgActiveCalories,
    this.avgHeartRate,
    this.avgSleepMinutes,
  });

  const WearableWeeklySummary.empty()
      : daysSynced = 0,
        avgSteps = 0,
        avgActiveCalories = 0,
        avgHeartRate = null,
        avgSleepMinutes = null;

  final int daysSynced;
  final int avgSteps;
  final double avgActiveCalories;
  final int? avgHeartRate;
  final int? avgSleepMinutes;

  @override
  List<Object?> get props => [
        daysSynced,
        avgSteps,
        avgActiveCalories,
        avgHeartRate,
        avgSleepMinutes,
      ];
}

/// Plateau detection status computed over 14 days of weight history and 7-day calorie adherence.
class PlateauAlert extends Equatable {
  const PlateauAlert({
    required this.triggered,
    required this.status,
    this.weightDeltaKg,
    this.recentAvgWeightKg,
    this.priorAvgWeightKg,
    required this.calorieAdherencePct,
    required this.messageKey,
  });

  const PlateauAlert.none()
      : triggered = false,
        status = 'insufficient_data',
        weightDeltaKg = null,
        recentAvgWeightKg = null,
        priorAvgWeightKg = null,
        calorieAdherencePct = 0,
        messageKey = 'insufficient_weight_history';

  final bool triggered;
  final String status;
  final double? weightDeltaKg;
  final double? recentAvgWeightKg;
  final double? priorAvgWeightKg;
  final double calorieAdherencePct;
  final String messageKey;

  @override
  List<Object?> get props => [
        triggered,
        status,
        weightDeltaKg,
        recentAvgWeightKg,
        priorAvgWeightKg,
        calorieAdherencePct,
        messageKey,
      ];
}

/// Read-only advisory suggesting a calorie review after >=14 days of weight history.
class CalorieAdvisory extends Equatable {
  const CalorieAdvisory({
    required this.shouldReview,
    required this.reason,
    this.weeklyRateKg,
    this.suggestedDeltaKcal,
    required this.messageKey,
  });

  final bool shouldReview;
  final String reason;
  final double? weeklyRateKg;
  final int? suggestedDeltaKcal;
  final String messageKey;

  @override
  List<Object?> get props => [
        shouldReview,
        reason,
        weeklyRateKg,
        suggestedDeltaKcal,
        messageKey,
      ];
}

/// 7-day adherence summary and plateau status returned by `/analytics/weekly-adherence`.
class WeeklyAdherenceReport extends Equatable {
  const WeeklyAdherenceReport({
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

  @override
  List<Object?> get props => [
        timezone,
        startDate,
        endDate,
        calorieAdherencePct,
        hydrationAdherencePct,
        trainingSessionsCompleted,
        trainingSessionsPlanned,
        trainingAdherencePct,
        streakDays,
        wearableSummary,
        plateau,
        calorieAdvisory,
      ];
}

/// Adherence ring classification for a single calendar day.
enum CalendarDayStatus {
  onTarget('on_target'),
  slightlyOver('slightly_over'),
  overTarget('over_target'),
  empty('empty');

  const CalendarDayStatus(this.apiValue);
  final String apiValue;

  static CalendarDayStatus fromApi(String raw) {
    return CalendarDayStatus.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => CalendarDayStatus.empty,
    );
  }
}

/// Daily calorie/water adherence summary for a calendar ring cell.
class CalendarDaySummary extends Equatable {
  const CalendarDaySummary({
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
  final CalendarDayStatus status;

  @override
  List<Object?> get props => [
        date,
        caloriesConsumed,
        caloriesTarget,
        waterMl,
        mealCount,
        status,
      ];
}

/// Range of calendar adherence ring summaries.
class CalendarRangeSummary extends Equatable {
  const CalendarRangeSummary({
    required this.startDate,
    required this.endDate,
    required this.days,
  });

  const CalendarRangeSummary.empty()
      : startDate = '',
        endDate = '',
        days = const [];

  final String startDate;
  final String endDate;
  final List<CalendarDaySummary> days;

  @override
  List<Object?> get props => [startDate, endDate, days];
}

/// Achievable milestone badge derived from real user logs.
class MilestoneBadge extends Equatable {
  const MilestoneBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.target,
    required this.progress,
    required this.unlocked,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final int target;
  final int progress;
  final bool unlocked;

  @override
  List<Object?> get props => [
        id,
        title,
        description,
        category,
        target,
        progress,
        unlocked,
      ];
}

/// Streaks and milestone badges summary returned by `/analytics/milestones`.
class MilestonesReport extends Equatable {
  const MilestonesReport({
    required this.currentStreak,
    required this.longestStreak,
    required this.unlockedCount,
    required this.totalCount,
    required this.weekDays,
    required this.badges,
  });

  const MilestonesReport.empty()
      : currentStreak = 0,
        longestStreak = 0,
        unlockedCount = 0,
        totalCount = 0,
        weekDays = const [false, false, false, false, false, false, false],
        badges = const [];

  final int currentStreak;
  final int longestStreak;
  final int unlockedCount;
  final int totalCount;
  final List<bool> weekDays;
  final List<MilestoneBadge> badges;

  @override
  List<Object?> get props => [
        currentStreak,
        longestStreak,
        unlockedCount,
        totalCount,
        weekDays,
        badges,
      ];
}

/// Pose category for a locally stored private progress photo.
enum ProgressPhotoCategory {
  front('front', 'Frontal'),
  side('side', 'Perfil'),
  back('back', 'Espalda');

  const ProgressPhotoCategory(this.apiValue, this.labelEs);
  final String apiValue;
  final String labelEs;

  static ProgressPhotoCategory fromApi(String raw) {
    return ProgressPhotoCategory.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => ProgressPhotoCategory.front,
    );
  }
}

/// Metadata-only record for a private local progress photo.
class ProgressPhoto extends Equatable {
  const ProgressPhoto({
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
  final ProgressPhotoCategory category;
  final double? weightKgSnapshot;
  final DateTime takenAt;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        fileName,
        category,
        weightKgSnapshot,
        takenAt,
        createdAt,
      ];
}
