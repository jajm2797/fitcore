import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/entities/meal_schedule.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/entities/recipe.dart';
import '../models/nutrition_models.dart';
import '../models/sprint11_models.dart';

/// Remote HTTP contract for Sprint 11 meal schedules and recipes endpoints.
abstract interface class Sprint11NutritionRemoteDataSource {
  Future<List<MealScheduleModel>> getMealSchedules();
  Future<List<MealScheduleModel>> saveMealSchedules(
    List<MealSchedule> schedules,
  );

  Future<List<RecipeModel>> listRecipes();
  Future<RecipeModel> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  });
  Future<void> deleteRecipe(String recipeId);
  Future<MealLogModel> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  });
}

/// Dio implementation of [Sprint11NutritionRemoteDataSource].
class DioSprint11NutritionRemoteDataSource
    implements Sprint11NutritionRemoteDataSource {
  const DioSprint11NutritionRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<MealScheduleModel>> getMealSchedules() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/nutrition/meal-schedules',
      );
      final data = response.data;
      if (data == null || data['schedules'] is! List) {
        return const [];
      }
      return (data['schedules'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MealScheduleModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<MealScheduleModel>> saveMealSchedules(
    List<MealSchedule> schedules,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/nutrition/meal-schedules',
        data: <String, dynamic>{
          'schedules': schedules
              .map(
                (s) => <String, dynamic>{
                  'meal_type': s.mealType.apiValue,
                  'label': s.label,
                  'scheduled_time': s.scheduledTime,
                  'enabled': s.enabled,
                },
              )
              .toList(growable: false),
        },
      );
      final data = response.data;
      if (data == null || data['schedules'] is! List) {
        return const [];
      }
      return (data['schedules'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MealScheduleModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<RecipeModel>> listRecipes() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/nutrition/recipes',
      );
      final data = response.data;
      if (data == null || data['recipes'] is! List) {
        return const [];
      }
      return (data['recipes'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(RecipeModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<RecipeModel> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/nutrition/recipes',
        data: <String, dynamic>{
          'name': name,
          'servings': servings,
          'ingredients': ingredients
              .map(
                (i) => <String, dynamic>{
                  'name': i.name,
                  'grams': i.grams,
                  'kcal': i.kcal,
                  'protein_g': i.proteinG,
                  'carbs_g': i.carbsG,
                  'fat_g': i.fatG,
                },
              )
              .toList(growable: false),
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return RecipeModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> deleteRecipe(String recipeId) async {
    try {
      await _dio.delete<void>('/nutrition/recipes/$recipeId');
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<MealLogModel> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/nutrition/recipes/$recipeId/log',
        data: <String, dynamic>{
          'meal_type': mealType.apiValue,
          'servings_eaten': servingsEaten,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return MealLogModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
