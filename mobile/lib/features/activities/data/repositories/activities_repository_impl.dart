import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/activity_entities.dart';
import '../../domain/repositories/activities_repository.dart';
import '../datasources/activities_remote_datasource.dart';

/// Repository implementation mapping activity API calls into [Failure] or domain entities.
class ActivitiesRepositoryImpl implements ActivitiesRepository {
  const ActivitiesRepositoryImpl(this._remoteDataSource);

  final ActivitiesRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, DailyActivitySummary>> getDailyActivities({
    String? date,
    String? tz,
  }) async {
    try {
      final model = await _remoteDataSource.getDailyActivities(
        date: date,
        tz: tz,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, ActivityLog>> logActivity(
    LogActivityParams params,
  ) async {
    try {
      final model = await _remoteDataSource.logActivity(params);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, void>> deleteActivity(String activityId) async {
    try {
      await _remoteDataSource.deleteActivity(activityId);
      return const Right(null);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on NotFoundException catch (e) {
      return Left(NotFoundFailure(e.message));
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
