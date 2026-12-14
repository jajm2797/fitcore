import 'package:dio/dio.dart';

import '../error/exceptions.dart';

/// Maps [DioException] errors into typed data-layer [ApiException] instances.
ApiException mapDioException(DioException error) {
  final statusCode = error.response?.statusCode;
  final data = error.response?.data;

  String? code;
  String? serverMessage;
  if (data is Map<String, dynamic>) {
    final errObj = data['error'];
    if (errObj is Map<String, dynamic>) {
      code = errObj['code'] as String?;
      serverMessage = errObj['message'] as String?;
    }
  }

  if (statusCode == 401) {
    return UnauthorizedException(
      code: code ?? 'unauthorized',
      message: serverMessage ?? 'Sesión no autorizada o expirada.',
    );
  }
  if (statusCode == 404) {
    return NotFoundException(
      code: code ?? 'not_found',
      message: serverMessage ?? 'Recurso no encontrado.',
    );
  }
  if (error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.sendTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.connectionError) {
    return const ApiException(
      code: 'network_error',
      message: 'Sin conexión con el servidor FitCore.',
    );
  }

  return ApiException(
    statusCode: statusCode,
    code: code,
    message: serverMessage ?? 'Error inesperado al procesar la solicitud.',
  );
}
