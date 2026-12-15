import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../models/analytics_models.dart';

/// Remote HTTP contract for `/analytics/*` endpoints.
abstract interface class AnalyticsRemoteDataSource {
  Future<ProgressAnalyticsModel> getProgress({
    required int days,
    String? tz,
  });

  Future<WeeklyAdherenceReportModel> getWeeklyAdherence({String? tz});
}

/// Dio implementation of [AnalyticsRemoteDataSource].
class DioAnalyticsRemoteDataSource implements AnalyticsRemoteDataSource {
  const DioAnalyticsRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<ProgressAnalyticsModel> getProgress({
    required int days,
    String? tz,
  }) async {
    try {
      final query = <String, dynamic>{'days': days};
      if (tz != null && tz.isNotEmpty) query['tz'] = tz;

      final response = await _dio.get<Map<String, dynamic>>(
        '/analytics/progress',
        queryParameters: query,
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return ProgressAnalyticsModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WeeklyAdherenceReportModel> getWeeklyAdherence({String? tz}) async {
    try {
      final query = <String, dynamic>{};
      if (tz != null && tz.isNotEmpty) query['tz'] = tz;

      final response = await _dio.get<Map<String, dynamic>>(
        '/analytics/weekly-adherence',
        queryParameters: query,
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return WeeklyAdherenceReportModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
