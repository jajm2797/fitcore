import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/nutrition_entities.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/recipe_repository.dart';

enum RecipesStatus { initial, loading, loaded, submitting, logged, error }

class RecipesState extends Equatable {
  const RecipesState({
    this.status = RecipesStatus.initial,
    this.recipes = const [],
    this.errorMessage,
  });

  final RecipesStatus status;
  final List<Recipe> recipes;
  final String? errorMessage;

  RecipesState copyWith({
    RecipesStatus? status,
    List<Recipe>? recipes,
    String? errorMessage,
  }) {
    return RecipesState(
      status: status ?? this.status,
      recipes: recipes ?? this.recipes,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, recipes, errorMessage];
}

/// Cubit managing user recipes CRUD and scaled meal logging.
class RecipesCubit extends Cubit<RecipesState> {
  RecipesCubit(this._repository) : super(const RecipesState());

  final RecipeRepository _repository;

  Future<void> loadRecipes() async {
    emit(state.copyWith(status: RecipesStatus.loading, errorMessage: null));
    final result = await _repository.listRecipes();
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: RecipesStatus.error,
          errorMessage: failure.message,
        ),
      ),
      (recipes) => emit(
        state.copyWith(
          status: RecipesStatus.loaded,
          recipes: recipes,
          errorMessage: null,
        ),
      ),
    );
  }

  Future<bool> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  }) async {
    emit(state.copyWith(status: RecipesStatus.submitting, errorMessage: null));
    final result = await _repository.createRecipe(
      name: name,
      servings: servings,
      ingredients: ingredients,
    );
    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: RecipesStatus.error,
            errorMessage: failure.message,
          ),
        );
        return false;
      },
      (created) {
        emit(
          state.copyWith(
            status: RecipesStatus.loaded,
            recipes: [created, ...state.recipes],
            errorMessage: null,
          ),
        );
        return true;
      },
    );
  }

  Future<void> deleteRecipe(String recipeId) async {
    final result = await _repository.deleteRecipe(recipeId);
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: RecipesStatus.error,
          errorMessage: failure.message,
        ),
      ),
      (_) => emit(
        state.copyWith(
          status: RecipesStatus.loaded,
          recipes: state.recipes.where((r) => r.id != recipeId).toList(),
          errorMessage: null,
        ),
      ),
    );
  }

  Future<bool> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  }) async {
    emit(state.copyWith(status: RecipesStatus.submitting, errorMessage: null));
    final result = await _repository.logRecipe(
      recipeId: recipeId,
      mealType: mealType,
      servingsEaten: servingsEaten,
    );
    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: RecipesStatus.error,
            errorMessage: failure.message,
          ),
        );
        return false;
      },
      (_) {
        emit(state.copyWith(status: RecipesStatus.logged, errorMessage: null));
        return true;
      },
    );
  }
}
