import 'package:equatable/equatable.dart';

import '../../../hydration/domain/entities/hydration_log.dart';

/// Meal occasion categories supported by the API.
enum MealType {
  breakfast('breakfast', 'Desayuno'),
  lunch('lunch', 'Almuerzo'),
  dinner('dinner', 'Cena'),
  snack('snack', 'Snack');

  const MealType(this.apiValue, this.labelEs);

  final String apiValue;
  final String labelEs;

  static MealType fromApi(String raw) {
    return MealType.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => MealType.lunch,
    );
  }
}

/// Origin of a meal entry.
enum MealSource {
  manual('manual'),
  aiPhoto('ai_photo');

  const MealSource(this.apiValue);

  final String apiValue;

  static MealSource fromApi(String raw) {
    return MealSource.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => MealSource.manual,
    );
  }
}

/// Domain entity representing a persisted meal log.
class MealLog extends Equatable {
  const MealLog({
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
  final MealType mealType;
  final String name;
  final MealSource source;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String? notes;
  final DateTime loggedAt;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        mealType,
        name,
        source,
        calories,
        proteinG,
        carbsG,
        fatsG,
        notes,
        loggedAt,
        createdAt,
      ];
}

/// Unpersisted nutritional estimate returned by Gemini Vision.
class MealEstimate extends Equatable {
  const MealEstimate({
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

  @override
  List<Object?> get props => [
        name,
        calories,
        proteinG,
        carbsG,
        fatsG,
        confidence,
        notes,
      ];
}

/// Daily nutrition and hydration aggregation for a single UTC date.
class DailyIntakeSummary extends Equatable {
  const DailyIntakeSummary({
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

  const DailyIntakeSummary.empty({
    this.date = '',
    this.hydrationTargetMl = 2000,
  })  : totalCalories = 0,
        totalProteinG = 0,
        totalCarbsG = 0,
        totalFatsG = 0,
        meals = const [],
        hydrationTotalMl = 0,
        hydrationLogs = const [];

  final String date;
  final double totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatsG;
  final List<MealLog> meals;
  final int hydrationTotalMl;
  final int hydrationTargetMl;
  final List<HydrationLog> hydrationLogs;

  @override
  List<Object?> get props => [
        date,
        totalCalories,
        totalProteinG,
        totalCarbsG,
        totalFatsG,
        meals,
        hydrationTotalMl,
        hydrationTargetMl,
        hydrationLogs,
      ];
}
