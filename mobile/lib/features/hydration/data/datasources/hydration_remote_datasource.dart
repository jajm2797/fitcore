import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/dio_error_mapper.dart';
import '../models/hydration_log_model.dart';

/// Remote HTTP contract for `/hydration/*` endpoints.
abstract interface class HydrationRemoteDataSource {
  Future<HydrationLogModel> logWater({required int amountMl});
}

/// Dio implementation of [HydrationRemoteDataSource].
class DioHydrationRemoteDataSource implements HydrationRemoteDataSource {
  const DioHydrationRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<HydrationLogModel> logWater({required int amountMl}) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/hydration/logs',
        data: <String, dynamic>{'amount_ml': amountMl},
      );
      final data = response.data;
      if (data == null) {
        throw const ApiException(message: 'Respuesta vacía del servidor.');
      }
      return HydrationLogModel.fromJson(data);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
