import 'package:equatable/equatable.dart';

import 'nutrition_entities.dart';

/// Origin of a food catalog item.
enum FoodSource {
  catalog('catalog'),
  custom('custom');

  const FoodSource(this.apiValue);

  final String apiValue;

  static FoodSource fromApi(String raw) {
    return FoodSource.values.firstWhere(
      (e) => e.apiValue == raw,
      orElse: () => FoodSource.catalog,
    );
  }
}

/// Proportional calories and macronutrients computed for a specific gram portion.
class PortionMacros extends Equatable {
  const PortionMacros({
    required this.grams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
  });

  final double grams;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;

  @override
  List<Object?> get props => [grams, calories, proteinG, carbsG, fatsG];
}

/// Domain entity representing a catalog or user-created food with values per 100g.
class FoodItem extends Equatable {
  const FoodItem({
    required this.id,
    this.userId,
    required this.name,
    this.brand,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.isFavorite = false,
    required this.source,
  });

  final String id;
  final String? userId;
  final String name;
  final String? brand;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final bool isFavorite;
  final FoodSource source;

  /// Computes proportional calories and macros for [grams] (0 < grams <= 5000).
  PortionMacros calculateForGrams(double grams) {
    if (grams.isNaN || grams.isInfinite || grams <= 0 || grams > 5000) {
      throw ArgumentError.value(
        grams,
        'grams',
        'Must be greater than 0 and at most 5000',
      );
    }
    final factor = grams / 100.0;
    return PortionMacros(
      grams: _round2(grams),
      calories: _round2(caloriesPer100g * factor),
      proteinG: _round2(proteinPer100g * factor),
      carbsG: _round2(carbsPer100g * factor),
      fatsG: _round2(fatPer100g * factor),
    );
  }

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        brand,
        caloriesPer100g,
        proteinPer100g,
        carbsPer100g,
        fatPer100g,
        isFavorite,
        source,
      ];
}

/// Domain entity representing a saved frequent/favorite meal template.
class FavoriteMeal extends Equatable {
  const FavoriteMeal({
    required this.id,
    required this.userId,
    required this.mealType,
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final MealType mealType;
  final String name;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        userId,
        mealType,
        name,
        calories,
        proteinG,
        carbsG,
        fatsG,
        createdAt,
      ];
}
