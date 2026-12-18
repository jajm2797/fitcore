import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/food_entities.dart';
import '../entities/nutrition_entities.dart';
import '../entities/parsed_food_item.dart';

/// Parameters for creating a custom food item in the user's catalog.
class CreateFoodParams extends Equatable {
  const CreateFoodParams({
    required this.name,
    this.brand,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    this.isFavorite = false,
  });

  final String name;
  final String? brand;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final bool isFavorite;

  @override
  List<Object?> get props => [
        name,
        brand,
        caloriesPer100g,
        proteinPer100g,
        carbsPer100g,
        fatPer100g,
        isFavorite,
      ];
}

/// Parameters for saving a frequent/favorite meal template.
class CreateFavoriteMealParams extends Equatable {
  const CreateFavoriteMealParams({
    required this.mealType,
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
  });

  final MealType mealType;
  final String name;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;

  @override
  List<Object?> get props => [
        mealType,
        name,
        calories,
        proteinG,
        carbsG,
        fatsG,
      ];
}

/// Domain repository contract for food catalog search/creation and favorite meals.
abstract interface class FoodCatalogRepository {
  Future<Either<Failure, List<FoodItem>>> searchFoods({
    String query = '',
    int limit = 25,
  });

  Future<Either<Failure, FoodItem>> createFood(CreateFoodParams params);

  Future<Either<Failure, List<FavoriteMeal>>> listFavoriteMeals();

  Future<Either<Failure, FavoriteMeal>> createFavoriteMeal(
    CreateFavoriteMealParams params,
  );

  Future<Either<Failure, void>> deleteFavoriteMeal(String favoriteId);

  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code);

  Future<Either<Failure, List<FrequentFood>>> listFrequentFoods({
    int limit = 10,
  });

  Future<Either<Failure, NutritionLabelOCR>> extractNutritionLabel(
    String filePath,
  );

  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(String text);
}
