import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/repositories/activities_repository.dart';
import '../models/activity_models.dart';

/// Remote HTTP contract for `/activities/*` endpoints.
abstract interface class ActivitiesRemoteDataSource {
  Future<DailyActivitySummaryModel> getDailyActivities({
    String? date,
    String? tz,
  });

  Future<ActivityLogModel> logActivity(LogActivityParams params);

  Future<void> deleteActivity(String activityId);
}

/// Dio implementation of [ActivitiesRemoteDataSource].
class DioActivitiesRemoteDataSource implements ActivitiesRemoteDataSource {
  const DioActivitiesRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<DailyActivitySummaryModel> getDailyActivities({
    String? date,
    String? tz,
  }) async {
    try {
      final query = <String, dynamic>{};
      if (date != null && date.isNotEmpty) query['date'] = date;
      if (tz != null && tz.isNotEmpty) query['tz'] = tz;

      final response = await _dio.get<Map<String, dynamic>>(
        '/activities/daily',
        queryParameters: query.isEmpty ? null : query,
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return DailyActivitySummaryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<ActivityLogModel> logActivity(LogActivityParams params) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/activities',
        data: <String, dynamic>{
          'activity_type': params.activityType.apiValue,
          'title': params.title,
          'duration_minutes': params.durationMinutes,
          'calories_burned': params.caloriesBurned,
          if (params.notes != null) 'notes': params.notes,
          if (params.performedAt != null)
            'performed_at': params.performedAt!.toUtc().toIso8601String(),
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return ActivityLogModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> deleteActivity(String activityId) async {
    try {
      await _dio.delete<void>('/activities/$activityId');
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
