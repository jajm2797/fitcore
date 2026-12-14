import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/auth_user.dart';
import '../repositories/auth_repository.dart';

/// Authenticates the user via Google Sign-In and opens a FitCore JWT session.
class SignInWithGoogleUseCase {
  const SignInWithGoogleUseCase(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AuthUser>> call() => _repository.signInWithGoogle();
}

/// Checks stored credentials and fetches the current authenticated user profile.
class RestoreSessionUseCase {
  const RestoreSessionUseCase(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AuthUser?>> call() => _repository.restoreSession();
}

/// Terminates the local session and clears stored tokens.
class SignOutUseCase {
  const SignOutUseCase(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, Unit>> call() => _repository.signOut();
}
