import 'package:dio/dio.dart';

import '../../../../core/network/dio_error_mapper.dart';
import '../models/health_daily_metric_model.dart';

/// Remote API contract for daily Health Connect wearable metrics.
abstract class HealthMetricsRemoteDataSource {
  Future<HealthDailyMetricModel> upsertDailyMetric(
    HealthDailyMetricModel model, {
    required String timezone,
  });

  Future<HealthDailyMetricModel?> getDailyMetric(
    String date, {
    required String timezone,
  });
}

/// Dio implementation communicating with `/api/v1/health/daily`.
class DioHealthMetricsRemoteDataSource implements HealthMetricsRemoteDataSource {
  const DioHealthMetricsRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<HealthDailyMetricModel> upsertDailyMetric(
    HealthDailyMetricModel model, {
    required String timezone,
  }) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/health/daily',
        queryParameters: <String, dynamic>{'tz': timezone},
        data: <String, dynamic>{
          'metrics': <Map<String, dynamic>>[model.toUpsertJson()],
        },
      );
      final data = response.data ?? <String, dynamic>{};
      final list = data['metrics'] as List<dynamic>?;
      if (list == null || list.isEmpty) {
        return model;
      }
      return HealthDailyMetricModel.fromJson(
        Map<String, dynamic>.from(list.first as Map),
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<HealthDailyMetricModel?> getDailyMetric(
    String date, {
    required String timezone,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/health/daily',
        queryParameters: <String, dynamic>{
          'date': date,
          'tz': timezone,
        },
      );
      final data = response.data;
      if (data == null) return null;
      return HealthDailyMetricModel.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }
      throw mapDioException(e);
    }
  }
}
