import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/nutrition_entities.dart';
import '../entities/recipe.dart';

/// Domain repository contract for user recipes and recipe meal logging.
abstract interface class RecipeRepository {
  Future<Either<Failure, List<Recipe>>> listRecipes();

  Future<Either<Failure, Recipe>> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  });

  Future<Either<Failure, void>> deleteRecipe(String recipeId);

  Future<Either<Failure, MealLog>> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  });
}
