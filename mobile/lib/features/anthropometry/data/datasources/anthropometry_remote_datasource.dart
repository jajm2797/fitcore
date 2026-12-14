import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../../domain/repositories/anthropometry_repository.dart';
import '../models/biometrics_models.dart';

/// Remote HTTP contract for `/biometrics/*` endpoints.
abstract interface class AnthropometryRemoteDataSource {
  Future<BiometricSummaryModel> getSummary();
  Future<BiometricSummaryModel> upsertProfile(
    UpsertBiometricProfileParams params,
  );
  Future<WeightLogEntryModel> logWeight(LogWeightParams params);
  Future<List<WeightLogEntryModel>> getWeights({
    required int limit,
    required int offset,
  });
}

/// Dio implementation of [AnthropometryRemoteDataSource].
class DioAnthropometryRemoteDataSource
    implements AnthropometryRemoteDataSource {
  const DioAnthropometryRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<BiometricSummaryModel> getSummary() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/biometrics/summary');
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return BiometricSummaryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<BiometricSummaryModel> upsertProfile(
    UpsertBiometricProfileParams params,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/biometrics/profile',
        data: upsertProfileParamsToJson(params),
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return BiometricSummaryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<WeightLogEntryModel> logWeight(LogWeightParams params) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/biometrics/weights',
        data: <String, dynamic>{
          'weight_kg': params.weightKg,
          if (params.bodyFatPct != null) 'body_fat_pct': params.bodyFatPct,
          if (params.waistCm != null) 'waist_cm': params.waistCm,
          if (params.notes != null) 'notes': params.notes,
          if (params.recordedAt != null)
            'recorded_at': params.recordedAt!.toUtc().toIso8601String(),
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return WeightLogEntryModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<WeightLogEntryModel>> getWeights({
    required int limit,
    required int offset,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/biometrics/weights',
        queryParameters: <String, dynamic>{
          'limit': limit,
          'offset': offset,
        },
      );
      final items = (response.data?['items'] as List<dynamic>?) ?? const [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(WeightLogEntryModel.fromJson)
          .toList(growable: false);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
