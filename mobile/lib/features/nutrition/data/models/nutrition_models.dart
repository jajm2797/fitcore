import '../../../hydration/data/models/hydration_log_model.dart';
import '../../domain/entities/nutrition_entities.dart';

/// Data transfer model for [MealLog].
class MealLogModel {
  const MealLogModel({
    required this.id,
    required this.userId,
    required this.mealType,
    required this.name,
    required this.source,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.notes,
    required this.loggedAt,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String mealType;
  final String name;
  final String source;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String? notes;
  final DateTime loggedAt;
  final DateTime createdAt;

  factory MealLogModel.fromJson(Map<String, dynamic> json) {
    return MealLogModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      mealType: json['meal_type'] as String,
      name: json['name'] as String,
      source: json['source'] as String,
      calories: (json['calories'] as num).toDouble(),
      proteinG: (json['protein_g'] as num).toDouble(),
      carbsG: (json['carbs_g'] as num).toDouble(),
      fatsG: (json['fats_g'] as num).toDouble(),
      notes: json['notes'] as String?,
      loggedAt: DateTime.parse(json['logged_at'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  MealLog toEntity() => MealLog(
        id: id,
        userId: userId,
        mealType: MealType.fromApi(mealType),
        name: name,
        source: MealSource.fromApi(source),
        calories: calories,
        proteinG: proteinG,
        carbsG: carbsG,
        fatsG: fatsG,
        notes: notes,
        loggedAt: loggedAt,
        createdAt: createdAt,
      );
}

/// Data transfer model for [MealEstimate].
class MealEstimateModel {
  const MealEstimateModel({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.confidence,
    required this.notes,
  });

  final String name;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String confidence;
  final String notes;

  factory MealEstimateModel.fromJson(Map<String, dynamic> json) {
    return MealEstimateModel(
      name: json['name'] as String,
      calories: (json['calories'] as num).toDouble(),
      proteinG: (json['protein_g'] as num).toDouble(),
      carbsG: (json['carbs_g'] as num).toDouble(),
      fatsG: (json['fats_g'] as num).toDouble(),
      confidence: (json['confidence'] as String?) ?? 'medium',
      notes: (json['notes'] as String?) ?? '',
    );
  }

  MealEstimate toEntity() => MealEstimate(
        name: name,
        calories: calories,
        proteinG: proteinG,
        carbsG: carbsG,
        fatsG: fatsG,
        confidence: confidence,
        notes: notes,
      );
}

/// Data transfer model for [DailyIntakeSummary].
class DailyIntakeSummaryModel {
  const DailyIntakeSummaryModel({
    required this.date,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatsG,
    required this.meals,
    required this.hydrationTotalMl,
    required this.hydrationTargetMl,
    required this.hydrationLogs,
  });

  final String date;
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatsG;
  final List<MealLogModel> meals;
  final int hydrationTotalMl;
  final int hydrationTargetMl;
  final List<HydrationLogModel> hydrationLogs;

  factory DailyIntakeSummaryModel.fromJson(Map<String, dynamic> json) {
    final mealsJson = (json['meals'] as List<dynamic>?) ?? const [];
    final hydrationJson =
        (json['hydration_logs'] as List<dynamic>?) ?? const [];

    return DailyIntakeSummaryModel(
      date: json['date'] as String,
      totalCalories: (json['total_calories'] as num).toDouble(),
      totalProteinG: (json['total_protein_g'] as num).toDouble(),
      totalCarbsG: (json['total_carbs_g'] as num).toDouble(),
      totalFatsG: (json['total_fats_g'] as num).toDouble(),
      meals: mealsJson
          .map((e) => MealLogModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      hydrationTotalMl: (json['hydration_total_ml'] as num).toInt(),
      hydrationTargetMl: (json['hydration_target_ml'] as num).toInt(),
      hydrationLogs: hydrationJson
          .map((e) => HydrationLogModel.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }

  DailyIntakeSummary toEntity() => DailyIntakeSummary(
        date: date,
        totalCalories: totalCalories,
        totalProteinG: totalProteinG,
        totalCarbsG: totalCarbsG,
        totalFatsG: totalFatsG,
        meals: meals.map((m) => m.toEntity()).toList(growable: false),
        hydrationTotalMl: hydrationTotalMl,
        hydrationTargetMl: hydrationTargetMl,
        hydrationLogs:
            hydrationLogs.map((h) => h.toEntity()).toList(growable: false),
      );
}
