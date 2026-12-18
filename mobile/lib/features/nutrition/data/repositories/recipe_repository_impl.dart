import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/recipe_repository.dart';
import '../datasources/sprint11_nutrition_remote_datasource.dart';

class RecipeRepositoryImpl implements RecipeRepository {
  const RecipeRepositoryImpl(this._remote);

  final Sprint11NutritionRemoteDataSource _remote;

  @override
  Future<Either<Failure, List<Recipe>>> listRecipes() async {
    try {
      final models = await _remote.listRecipes();
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudieron cargar las recetas.'));
    }
  }

  @override
  Future<Either<Failure, Recipe>> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  }) async {
    try {
      final model = await _remote.createRecipe(
        name: name,
        servings: servings,
        ingredients: ingredients,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.statusCode == 400 || e.code == 'validation_error') {
        return Left(ValidationFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo guardar la receta.'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteRecipe(String recipeId) async {
    try {
      await _remote.deleteRecipe(recipeId);
      return const Right(null);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo eliminar la receta.'));
    }
  }

  @override
  Future<Either<Failure, MealLog>> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  }) async {
    try {
      final model = await _remote.logRecipe(
        recipeId: recipeId,
        mealType: mealType,
        servingsEaten: servingsEaten,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo registrar la receta.'));
    }
  }
}
