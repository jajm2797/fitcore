import 'package:equatable/equatable.dart';

/// Aggregated or per-serving macro totals for a recipe.
class RecipeMacros extends Equatable {
  const RecipeMacros({
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  @override
  List<Object?> get props => [kcal, proteinG, carbsG, fatG];
}

/// Single ingredient line inside a user recipe.
class RecipeIngredient extends Equatable {
  const RecipeIngredient({
    this.id = '',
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

  @override
  List<Object?> get props => [id, name, grams, kcal, proteinG, carbsG, fatG];
}

/// User-defined multi-ingredient recipe with per-serving macro calculation.
class Recipe extends Equatable {
  const Recipe({
    this.id = '',
    required this.name,
    required this.servings,
    required this.ingredients,
    this.totalMacrosOverride,
    this.perServingMacrosOverride,
  });

  final String id;
  final String name;
  final double servings;
  final List<RecipeIngredient> ingredients;
  final RecipeMacros? totalMacrosOverride;
  final RecipeMacros? perServingMacrosOverride;

  RecipeMacros get totalMacros {
    if (totalMacrosOverride != null) return totalMacrosOverride!;
    double kcal = 0;
    double protein = 0;
    double carbs = 0;
    double fat = 0;
    for (final ing in ingredients) {
      kcal += ing.kcal;
      protein += ing.proteinG;
      carbs += ing.carbsG;
      fat += ing.fatG;
    }
    return RecipeMacros(
      kcal: _round2(kcal),
      proteinG: _round2(protein),
      carbsG: _round2(carbs),
      fatG: _round2(fat),
    );
  }

  RecipeMacros get perServingMacros {
    if (perServingMacrosOverride != null) return perServingMacrosOverride!;
    return scaleForServings(1.0);
  }

  RecipeMacros scaleForServings(double servingsEaten) {
    if (servings <= 0 || servingsEaten <= 0) {
      return const RecipeMacros(kcal: 0, proteinG: 0, carbsG: 0, fatG: 0);
    }
    final total = totalMacros;
    final factor = servingsEaten / servings;
    return RecipeMacros(
      kcal: _round2(total.kcal * factor),
      proteinG: _round2(total.proteinG * factor),
      carbsG: _round2(total.carbsG * factor),
      fatG: _round2(total.fatG * factor),
    );
  }

  static double _round2(double v) => (v * 100).roundToDouble() / 100;

  @override
  List<Object?> get props => [id, name, servings, ingredients];
}
