import '../../domain/entities/meal_schedule.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/entities/parsed_food_item.dart';
import '../../domain/entities/recipe.dart';

class ParsedFoodItemModel {
  const ParsedFoodItemModel({
    required this.name,
    required this.grams,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.confidence,
  });

  final String name;
  final double grams;
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final String confidence;

  factory ParsedFoodItemModel.fromJson(Map<String, dynamic> json) {
    return ParsedFoodItemModel(
      name: (json['name'] as String? ?? '').trim(),
      grams: (json['grams'] as num? ?? 0).toDouble(),
      kcal: (json['kcal'] as num? ?? 0).toDouble(),
      proteinG: (json['protein_g'] as num? ?? 0).toDouble(),
      carbsG: (json['carbs_g'] as num? ?? 0).toDouble(),
      fatG: (json['fat_g'] as num? ?? 0).toDouble(),
      confidence: (json['confidence'] as String? ?? 'medium').trim(),
    );
  }

  ParsedFoodItem toEntity() => ParsedFoodItem(
        name: name,
        grams: grams,
        kcal: kcal,
        proteinG: proteinG,
        carbsG: carbsG,
        fatG: fatG,
        confidence: confidence,
      );
}

class MealScheduleModel {
  const MealScheduleModel({
    required this.id,
    required this.mealType,
    required this.label,
    required this.scheduledTime,
    required this.enabled,
  });

  final String id;
  final String mealType;
  final String label;
  final String scheduledTime;
  final bool enabled;

  factory MealScheduleModel.fromJson(Map<String, dynamic> json) {
    return MealScheduleModel(
      id: json['id'] as String? ?? '',
      mealType: json['meal_type'] as String? ?? 'snack',
      label: json['label'] as String? ?? '',
      scheduledTime: json['scheduled_time'] as String? ?? '12:00',
      enabled: json['enabled'] as bool? ?? false,
    );
  }

  MealSchedule toEntity() => MealSchedule(
        id: id,
        mealType: MealType.fromApi(mealType),
        label: label,
        scheduledTime: scheduledTime,
        enabled: enabled,
      );
}

class RecipeIngredientModel {
  const RecipeIngredientModel({
    required this.id,
    required this.name,
    required this.grams,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final String id;
  final String name;
  final double grams;
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  factory RecipeIngredientModel.fromJson(Map<String, dynamic> json) {
    return RecipeIngredientModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      grams: (json['grams'] as num? ?? 0).toDouble(),
      kcal: (json['kcal'] as num? ?? 0).toDouble(),
      proteinG: (json['protein_g'] as num? ?? 0).toDouble(),
      carbsG: (json['carbs_g'] as num? ?? 0).toDouble(),
      fatG: (json['fat_g'] as num? ?? 0).toDouble(),
    );
  }

  RecipeIngredient toEntity() => RecipeIngredient(
        id: id,
        name: name,
        grams: grams,
        kcal: kcal,
        proteinG: proteinG,
        carbsG: carbsG,
        fatG: fatG,
      );
}

class RecipeModel {
  const RecipeModel({
    required this.id,
    required this.name,
    required this.servings,
    required this.totalMacros,
    required this.perServingMacros,
    required this.ingredients,
  });

  final String id;
  final String name;
  final double servings;
  final RecipeMacros totalMacros;
  final RecipeMacros perServingMacros;
  final List<RecipeIngredientModel> ingredients;

  factory RecipeModel.fromJson(Map<String, dynamic> json) {
    RecipeMacros parseMacros(Map<String, dynamic>? m) {
      if (m == null) {
        return const RecipeMacros(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0);
      }
      return RecipeMacros(
        kcal: (m['kcal'] as num? ?? 0).toDouble(),
        proteinG: (m['protein_g'] as num? ?? 0).toDouble(),
        carbsG: (m['carbs_g'] as num? ?? 0).toDouble(),
        fatG: (m['fat_g'] as num? ?? 0).toDouble(),
      );
    }

    final rawIngs = (json['ingredients'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RecipeIngredientModel.fromJson)
        .toList(growable: false);

    return RecipeModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      servings: (json['servings'] as num? ?? 1).toDouble(),
      totalMacros: parseMacros(json['total_macros'] as Map<String, dynamic>?),
      perServingMacros: parseMacros(
        json['per_serving_macros'] as Map<String, dynamic>?,
      ),
      ingredients: rawIngs,
    );
  }

  Recipe toEntity() => Recipe(
        id: id,
        name: name,
        servings: servings,
        ingredients: ingredients.map((i) => i.toEntity()).toList(growable: false),
        totalMacrosOverride: totalMacros,
        perServingMacrosOverride: perServingMacros,
      );
}
