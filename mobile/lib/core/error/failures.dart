import 'package:equatable/equatable.dart';

/// Domain-level failure contract independent of HTTP or storage frameworks.
sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Connectivity or timeout error reaching the FitCore API.
final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No pudimos conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.',
  ]);
}

/// Authentication error or expired/revoked credentials.
final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([
    super.message = 'Tu sesión expiró. Inicia sesión nuevamente.',
  ]);
}

/// Resource not found on the server (e.g., missing biometric onboarding profile).
final class NotFoundFailure extends Failure {
  const NotFoundFailure([
    super.message = 'Perfil biométrico aún no registrado.',
  ]);
}

/// Client or domain validation failure with a user-readable message.
final class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// User cancelled an interactive authentication flow.
final class CancelledFailure extends Failure {
  const CancelledFailure([
    super.message = 'Inicio de sesión cancelado.',
  ]);
}

/// Unexpected server-side error.
final class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'Ocurrió un problema en el servidor. Inténtalo en unos segundos.',
  ]);
}
