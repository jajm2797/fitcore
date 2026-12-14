import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/auth_user.dart';

/// Domain repository port for Google Sign-In authentication and JWT session lifecycle.
abstract interface class AuthRepository {
  /// Launches Google Sign-In, exchanges the ID token with FitCore backend, and persists JWT tokens.
  Future<Either<Failure, AuthUser>> signInWithGoogle();

  /// Restores an existing authenticated session from secure storage, returning `null` if none exists.
  Future<Either<Failure, AuthUser?>> restoreSession();

  /// Clears locally stored JWT credentials and signs out from the Google client.
  Future<Either<Failure, Unit>> signOut();
}
