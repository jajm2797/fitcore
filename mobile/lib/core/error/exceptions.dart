/// Base exception thrown by remote or local data sources.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.code,
    this.statusCode,
  });

  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => 'ApiException(status: $statusCode, code: $code, message: $message)';
}

/// Thrown when an API request fails with HTTP 401 and session refresh cannot recover.
class UnauthorizedException extends ApiException {
  const UnauthorizedException({
    super.message = 'Tu sesión expiró. Vuelve a iniciar sesión.',
    super.code = 'unauthorized',
  }) : super(statusCode: 401);
}

/// Thrown when a requested resource does not exist (HTTP 404).
class NotFoundException extends ApiException {
  const NotFoundException({
    super.message = 'Recurso no encontrado.',
    super.code = 'not_found',
  }) : super(statusCode: 404);
}

/// Thrown when the user dismisses the native Google Sign-In sheet.
class AuthCancelledException implements Exception {
  const AuthCancelledException();
}
