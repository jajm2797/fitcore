import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/repositories/food_catalog_repository.dart';
import '../models/food_models.dart';
import '../models/sprint11_models.dart';

/// Remote data source for food catalog search/creation and favorite meals.
abstract interface class FoodCatalogRemoteDataSource {
  Future<List<FoodItemModel>> searchFoods({
    String query = '',
    int limit = 25,
  });

  Future<FoodItemModel> createFood(CreateFoodParams params);

  Future<List<FavoriteMealModel>> listFavoriteMeals();

  Future<FavoriteMealModel> createFavoriteMeal(
    CreateFavoriteMealParams params,
  );

  Future<void> deleteFavoriteMeal(String favoriteId);

  Future<BarcodeFoodModel> lookupFoodByBarcode(String code);

  Future<List<FrequentFoodModel>> listFrequentFoods({int limit = 10});

  Future<NutritionLabelOCRModel> extractNutritionLabel(String filePath);

  Future<List<ParsedFoodItemModel>> parseMealText(String text);
}

/// Dio-backed implementation of [FoodCatalogRemoteDataSource].
class DioFoodCatalogRemoteDataSource implements FoodCatalogRemoteDataSource {
  const DioFoodCatalogRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<FoodItemModel>> searchFoods({
    String query = '',
    int limit = 25,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/foods',
      queryParameters: <String, dynamic>{
        if (query.trim().isNotEmpty) 'q': query.trim(),
        'limit': limit,
      },
    );
    final data = response.data;
    if (data == null || data['foods'] is! List) {
      throw const ApiException(message: 'Invalid food catalog response');
    }
    return (data['foods'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(FoodItemModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<FoodItemModel> createFood(CreateFoodParams params) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/foods',
      data: <String, dynamic>{
        'name': params.name.trim(),
        if (params.brand != null && params.brand!.trim().isNotEmpty)
          'brand': params.brand!.trim(),
        'calories_per_100g': params.caloriesPer100g,
        'protein_per_100g': params.proteinPer100g,
        'carbs_per_100g': params.carbsPer100g,
        'fat_per_100g': params.fatPer100g,
        'is_favorite': params.isFavorite,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty response creating food');
    }
    return FoodItemModel.fromJson(data);
  }

  @override
  Future<List<FavoriteMealModel>> listFavoriteMeals() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/nutrition/favorites',
    );
    final data = response.data;
    if (data == null || data['favorites'] is! List) {
      throw const ApiException(message: 'Invalid favorites response');
    }
    return (data['favorites'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(FavoriteMealModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<FavoriteMealModel> createFavoriteMeal(
    CreateFavoriteMealParams params,
  ) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/nutrition/favorites',
      data: <String, dynamic>{
        'meal_type': params.mealType.apiValue,
        'name': params.name.trim(),
        'calories': params.calories,
        'protein_g': params.proteinG,
        'carbs_g': params.carbsG,
        'fats_g': params.fatsG,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty response creating favorite meal');
    }
    return FavoriteMealModel.fromJson(data);
  }

  @override
  Future<void> deleteFavoriteMeal(String favoriteId) async {
    await _dio.delete<void>('/nutrition/favorites/$favoriteId');
  }

  @override
  Future<BarcodeFoodModel> lookupFoodByBarcode(String code) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/foods/barcode/${code.trim()}',
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty barcode lookup response');
    }
    return BarcodeFoodModel.fromJson(data);
  }

  @override
  Future<List<FrequentFoodModel>> listFrequentFoods({int limit = 10}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/foods/frequent',
      queryParameters: <String, dynamic>{'limit': limit},
    );
    final data = response.data;
    if (data == null || data['foods'] is! List) {
      throw const ApiException(message: 'Invalid frequent foods response');
    }
    return (data['foods'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(FrequentFoodModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<NutritionLabelOCRModel> extractNutritionLabel(String filePath) async {
    final formData = FormData.fromMap(<String, dynamic>{
      'image': await MultipartFile.fromFile(filePath),
    });
    final response = await _dio.post<Map<String, dynamic>>(
      '/foods/nutrition-label/ocr',
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty nutrition label OCR response');
    }
    return NutritionLabelOCRModel.fromJson(data);
  }

  @override
  Future<List<ParsedFoodItemModel>> parseMealText(String text) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/foods/parse-text',
      data: <String, dynamic>{'text': text},
    );
    final data = response.data;
    if (data == null || data['items'] is! List) {
      throw const ApiException(message: 'Invalid parse-text response');
    }
    return (data['items'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(ParsedFoodItemModel.fromJson)
        .toList(growable: false);
  }
}
