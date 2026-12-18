import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../models/nutrition_models.dart';

/// Remote HTTP contract for `/nutrition/*` endpoints.
abstract interface class NutritionRemoteDataSource {
  Future<DailyIntakeSummaryModel> getDailyIntake({String? date, String? tz});
  Future<MealLogModel> logMeal(LogMealParams params);
  Future<void> deleteMeal(String mealId);
  Future<MealEstimateModel> estimateMealPhoto({
    required String filePath,
    String? hint,
  });
  Future<List<MealLogModel>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    String? mealType,
  });
}

/// Dio implementation of [NutritionRemoteDataSource].
class DioNutritionRemoteDataSource implements NutritionRemoteDataSource {
  const DioNutritionRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<DailyIntakeSummaryModel> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (date != null && date.isNotEmpty) query['date'] = date;
      if (tz != null && tz.isNotEmpty) query['tz'] = tz;
      final response = await _dio.get<Map<String, dynamic>>(
        '/nutrition/daily',
        queryParameters: query.isEmpty ? null : query,
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return DailyIntakeSummaryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<MealLogModel> logMeal(LogMealParams params) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/nutrition/meals',
        data: <String, dynamic>{
          'meal_type': params.mealType.apiValue,
          'name': params.name,
          'source': params.source.apiValue,
          'calories': params.calories,
          'protein_g': params.proteinG,
          'carbs_g': params.carbsG,
          'fats_g': params.fatsG,
          if (params.notes != null) 'notes': params.notes,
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

  @override
  Future<void> deleteMeal(String mealId) async {
    try {
      await _dio.delete<void>('/nutrition/meals/$mealId');
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<MealEstimateModel> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async {
    try {
      final formData = FormData.fromMap(<String, dynamic>{
        'image': await MultipartFile.fromFile(filePath),
        if (hint != null && hint.isNotEmpty) 'hint': hint,
      });
      final response = await _dio.post<Map<String, dynamic>>(
        '/nutrition/estimate-photo',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return MealEstimateModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<MealLogModel>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    String? mealType,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/nutrition/meals/copy',
        data: <String, dynamic>{
          'source_date': sourceDate,
          'target_date': targetDate,
          'tz_offset': tzOffsetMinutes,
          if (mealType != null && mealType.isNotEmpty) 'meal_type': mealType,
        },
      );
      final data = response.data;
      if (data == null || data['meals'] is! List) {
        return const [];
      }
      return (data['meals'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(MealLogModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
