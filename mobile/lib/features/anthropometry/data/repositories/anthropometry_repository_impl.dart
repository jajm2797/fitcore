import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/biometrics_entities.dart';
import '../../domain/repositories/anthropometry_repository.dart';
import '../datasources/anthropometry_remote_datasource.dart';

/// Concrete implementation of [AnthropometryRepository] translating data exceptions into domain [Failure]s.
class AnthropometryRepositoryImpl implements AnthropometryRepository {
  const AnthropometryRepositoryImpl(this._remoteDataSource);

  final AnthropometryRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, BiometricSummary>> getBiometricSummary() async {
    try {
      final summary = await _remoteDataSource.getSummary();
      return Right(summary);
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(e.message));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, BiometricSummary>> upsertBiometricProfile(
    UpsertBiometricProfileParams params,
  ) async {
    try {
      final summary = await _remoteDataSource.upsertProfile(params);
      return Right(summary);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, WeightLogEntry>> logWeight(
    LogWeightParams params,
  ) async {
    try {
      final entry = await _remoteDataSource.logWeight(params);
      return Right(entry);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, List<WeightLogEntry>>> getWeightHistory({
    int limit = 30,
    int offset = 0,
  }) async {
    try {
      final items = await _remoteDataSource.getWeights(
        limit: limit,
        offset: offset,
      );
      return Right(items);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  Failure _mapApiFailure(ApiException e) {
    if (e.code == 'network_error') {
      return NetworkFailure(e.message);
    }
    if (e.statusCode == 400 || e.code == 'validation_error') {
      return ValidationFailure(e.message);
    }
    return ServerFailure(e.message);
  }
}
