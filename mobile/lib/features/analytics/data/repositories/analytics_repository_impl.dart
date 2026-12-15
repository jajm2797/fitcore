import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/analytics_entities.dart';
import '../../domain/repositories/analytics_repository.dart';
import '../datasources/analytics_remote_datasource.dart';

/// Repository implementation mapping analytics API calls into [Failure] or domain entities.
class AnalyticsRepositoryImpl implements AnalyticsRepository {
  const AnalyticsRepositoryImpl(this._remoteDataSource);

  final AnalyticsRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, ProgressAnalytics>> getProgress({
    required int days,
    String? tz,
  }) async {
    try {
      final model = await _remoteDataSource.getProgress(days: days, tz: tz);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        return Left(NetworkFailure(e.message));
      }
      if (e.statusCode == 400 || e.code == 'validation_error') {
        return Left(ValidationFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, WeeklyAdherenceReport>> getWeeklyAdherence({
    String? tz,
  }) async {
    try {
      final model = await _remoteDataSource.getWeeklyAdherence(tz: tz);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        return Left(NetworkFailure(e.message));
      }
      if (e.statusCode == 400 || e.code == 'validation_error') {
        return Left(ValidationFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }
}
