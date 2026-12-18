import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/entities/analytics_entities.dart';
import '../models/analytics_models.dart';

/// Remote HTTP contract for calendar rings, milestones, and progress photo metadata.
abstract interface class AnalyticsExtrasRemoteDataSource {
  Future<CalendarRangeSummaryModel> getCalendar({
    required String start,
    required String end,
    required int tzOffsetMinutes,
  });

  Future<MilestonesReportModel> getMilestones({
    required int tzOffsetMinutes,
  });

  Future<List<ProgressPhotoModel>> listProgressPhotos();

  Future<ProgressPhotoModel> createProgressPhoto({
    required String fileName,
    required ProgressPhotoCategory category,
    double? weightKgSnapshot,
    DateTime? takenAt,
  });

  Future<void> deleteProgressPhoto(String photoId);
}

/// Dio-backed implementation of [AnalyticsExtrasRemoteDataSource].
class DioAnalyticsExtrasRemoteDataSource
    implements AnalyticsExtrasRemoteDataSource {
  const DioAnalyticsExtrasRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<CalendarRangeSummaryModel> getCalendar({
    required String start,
    required String end,
    required int tzOffsetMinutes,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/analytics/calendar',
        queryParameters: <String, dynamic>{
          'start': start,
          'end': end,
          'tz_offset': tzOffsetMinutes,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return CalendarRangeSummaryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<MilestonesReportModel> getMilestones({
    required int tzOffsetMinutes,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/analytics/milestones',
        queryParameters: <String, dynamic>{'tz_offset': tzOffsetMinutes},
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return MilestonesReportModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<ProgressPhotoModel>> listProgressPhotos() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/progress/photos');
      final data = response.data;
      if (data == null || data['photos'] is! List) {
        throw const ApiException(message: 'Respuesta inválida de fotos.');
      }
      return (data['photos'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(ProgressPhotoModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<ProgressPhotoModel> createProgressPhoto({
    required String fileName,
    required ProgressPhotoCategory category,
    double? weightKgSnapshot,
    DateTime? takenAt,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/progress/photos',
        data: <String, dynamic>{
          'file_name': fileName,
          'category': category.apiValue,
          'weight_kg_snapshot': ?weightKgSnapshot,
          if (takenAt != null) 'taken_at': takenAt.toUtc().toIso8601String(),
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía al guardar foto.');
      }
      return ProgressPhotoModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> deleteProgressPhoto(String photoId) async {
    try {
      await _dio.delete<void>('/progress/photos/$photoId');
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
