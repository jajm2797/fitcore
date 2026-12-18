import '../../domain/entities/food_entities.dart';
import '../../domain/entities/nutrition_entities.dart';

/// Data transfer model for [FoodItem].
class FoodItemModel {
  const FoodItemModel({
    required this.id,
    this.userId,
    required this.name,
    this.brand,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,
    required this.isFavorite,
    required this.source,
  });

  factory FoodItemModel.fromJson(Map<String, dynamic> json) {
    return FoodItemModel(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String?,
      name: json['name'] as String? ?? '',
      brand: json['brand'] as String?,
      caloriesPer100g: (json['calories_per_100g'] as num?)?.toDouble() ?? 0,
      proteinPer100g: (json['protein_per_100g'] as num?)?.toDouble() ?? 0,
      carbsPer100g: (json['carbs_per_100g'] as num?)?.toDouble() ?? 0,
      fatPer100g: (json['fat_per_100g'] as num?)?.toDouble() ?? 0,
      isFavorite: json['is_favorite'] as bool? ?? false,
      source: json['source'] as String? ?? 'catalog',
    );
  }

  final String id;
  final String? userId;
  final String name;
  final String? brand;
  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final bool isFavorite;
  final String source;

  FoodItem toEntity() {
    return FoodItem(
      id: id,
      userId: userId,
      name: name,
      brand: brand,
      caloriesPer100g: caloriesPer100g,
      proteinPer100g: proteinPer100g,
      carbsPer100g: carbsPer100g,
      fatPer100g: fatPer100g,
      isFavorite: isFavorite,
      source: FoodSource.fromApi(source),
    );
  }
}

/// Data transfer model for [FavoriteMeal].
class FavoriteMealModel {
  const FavoriteMealModel({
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

  factory FavoriteMealModel.fromJson(Map<String, dynamic> json) {
    return FavoriteMealModel(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      mealType: json['meal_type'] as String? ?? 'lunch',
      name: json['name'] as String? ?? '',
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['protein_g'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbs_g'] as num?)?.toDouble() ?? 0,
      fatsG: (json['fats_g'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  final String id;
  final String userId;
  final String mealType;
  final String name;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final DateTime createdAt;

  FavoriteMeal toEntity() {
    return FavoriteMeal(
      id: id,
      userId: userId,
      mealType: MealType.fromApi(mealType),
      name: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatsG: fatsG,
      createdAt: createdAt,
    );
  }
}

/// Data transfer model for [BarcodeFood].
class BarcodeFoodModel {
  const BarcodeFoodModel({
    required this.barcode,
    required this.name,
    this.brand,
    required this.kcalPer100g,
    required this.proteinGPer100g,
    required this.carbsGPer100g,
    required this.fatGPer100g,
    this.servingSize,
    this.incomplete = false,
  });

  factory BarcodeFoodModel.fromJson(Map<String, dynamic> json) {
    return BarcodeFoodModel(
      barcode: json['barcode'] as String? ?? '',
      name: json['name'] as String? ?? '',
      brand: json['brand'] as String?,
      kcalPer100g: (json['kcal_per_100g'] as num?)?.toDouble() ?? 0,
      proteinGPer100g: (json['protein_g_per_100g'] as num?)?.toDouble() ?? 0,
      carbsGPer100g: (json['carbs_g_per_100g'] as num?)?.toDouble() ?? 0,
      fatGPer100g: (json['fat_g_per_100g'] as num?)?.toDouble() ?? 0,
      servingSize: json['serving_size'] as String?,
      incomplete: json['incomplete'] as bool? ?? false,
    );
  }

  final String barcode;
  final String name;
  final String? brand;
  final double kcalPer100g;
  final double proteinGPer100g;
  final double carbsGPer100g;
  final double fatGPer100g;
  final String? servingSize;
  final bool incomplete;

  BarcodeFood toEntity() {
    return BarcodeFood(
      barcode: barcode,
      name: name,
      brand: brand,
      kcalPer100g: kcalPer100g,
      proteinGPer100g: proteinGPer100g,
      carbsGPer100g: carbsGPer100g,
      fatGPer100g: fatGPer100g,
      servingSize: servingSize,
      incomplete: incomplete,
    );
  }
}

/// Data transfer model for [NutritionLabelOCR].
class NutritionLabelOCRModel {
  const NutritionLabelOCRModel({
    required this.kcalPer100g,
    required this.proteinGPer100g,
    required this.carbsGPer100g,
    required this.fatGPer100g,
    this.servingSize,
    required this.confidence,
  });

  factory NutritionLabelOCRModel.fromJson(Map<String, dynamic> json) {
    return NutritionLabelOCRModel(
      kcalPer100g: (json['kcal_per_100g'] as num?)?.toDouble() ?? 0,
      proteinGPer100g: (json['protein_g_per_100g'] as num?)?.toDouble() ?? 0,
      carbsGPer100g: (json['carbs_g_per_100g'] as num?)?.toDouble() ?? 0,
      fatGPer100g: (json['fat_g_per_100g'] as num?)?.toDouble() ?? 0,
      servingSize: json['serving_size'] as String?,
      confidence: json['confidence'] as String? ?? 'low',
    );
  }

  final double kcalPer100g;
  final double proteinGPer100g;
  final double carbsGPer100g;
  final double fatGPer100g;
  final String? servingSize;
  final String confidence;

  NutritionLabelOCR toEntity() {
    return NutritionLabelOCR(
      kcalPer100g: kcalPer100g,
      proteinGPer100g: proteinGPer100g,
      carbsGPer100g: carbsGPer100g,
      fatGPer100g: fatGPer100g,
      servingSize: servingSize,
      confidence: confidence,
    );
  }
}

/// Data transfer model for [FrequentFood].
class FrequentFoodModel {
  const FrequentFoodModel({
    required this.name,
    required this.mealType,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatsG,
    this.servingLabel,
    this.lastGrams,
    required this.logCount,
    required this.lastLoggedAt,
  });

  factory FrequentFoodModel.fromJson(Map<String, dynamic> json) {
    return FrequentFoodModel(
      name: json['name'] as String? ?? '',
      mealType: json['meal_type'] as String? ?? 'lunch',
      calories: (json['calories'] as num?)?.toDouble() ?? 0,
      proteinG: (json['protein_g'] as num?)?.toDouble() ?? 0,
      carbsG: (json['carbs_g'] as num?)?.toDouble() ?? 0,
      fatsG: (json['fats_g'] as num?)?.toDouble() ?? 0,
      servingLabel: json['serving_label'] as String?,
      lastGrams: (json['last_grams'] as num?)?.toDouble(),
      logCount: (json['log_count'] as num?)?.toInt() ?? 1,
      lastLoggedAt: DateTime.tryParse(json['last_logged_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  final String name;
  final String mealType;
  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatsG;
  final String? servingLabel;
  final double? lastGrams;
  final int logCount;
  final DateTime lastLoggedAt;

  FrequentFood toEntity() {
    return FrequentFood(
      name: name,
      mealType: MealType.fromApi(mealType),
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatsG: fatsG,
      servingLabel: servingLabel,
      lastGrams: lastGrams,
      logCount: logCount,
      lastLoggedAt: lastLoggedAt,
    );
  }
}
