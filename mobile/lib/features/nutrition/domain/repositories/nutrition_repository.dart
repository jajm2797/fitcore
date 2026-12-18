import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/nutrition_entities.dart';

/// Parameters for logging a meal entry.
class LogMealParams extends Equatable {
  const LogMealParams({
    required this.mealType,
    required this.name,
    required this.source,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.notes,
  });

  final MealType mealType;
  final String name;
  final MealSource source;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String? notes;

  @override
  List<Object?> get props => [
        mealType,
        name,
        source,
        calories,
        proteinG,
        carbsG,
        fatsG,
        notes,
      ];
}

/// Domain repository contract for nutrition and AI meal photo estimation.
abstract interface class NutritionRepository {
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  });
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params);
  Future<Either<Failure, void>> deleteMeal(String mealId);
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  });
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  });
}
