import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/token_storage.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';

/// Concrete implementation of [AuthRepository] coordinating Google Sign-In,
/// FitCore REST endpoints, and encrypted token persistence.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required GoogleIdTokenProvider googleProvider,
    required AuthRemoteDataSource remoteDataSource,
    required TokenStorage tokenStorage,
  })  : _googleProvider = googleProvider,
        _remoteDataSource = remoteDataSource,
        _tokenStorage = tokenStorage;

  final GoogleIdTokenProvider _googleProvider;
  final AuthRemoteDataSource _remoteDataSource;
  final TokenStorage _tokenStorage;

  @override
  Future<Either<Failure, AuthUser>> signInWithGoogle() async {
    try {
      final idToken = await _googleProvider.fetchIdToken();
      final session = await _remoteDataSource.authenticateWithGoogle(idToken);
      await _tokenStorage.saveTokens(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      return Right(session.user);
    } on AuthCancelledException {
      return const Left(CancelledFailure());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        return Left(NetworkFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, AuthUser?>> restoreSession() async {
    final stored = await _tokenStorage.readTokens();
    if (stored == null) {
      return const Right(null);
    }
    try {
      final user = await _remoteDataSource.getCurrentUser();
      return Right(user);
    } on UnauthorizedException {
      await _tokenStorage.clearTokens();
      return const Right(null);
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        return Left(NetworkFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> signOut() async {
    await _tokenStorage.clearTokens();
    await _googleProvider.signOut();
    return const Right(unit);
  }
}
