import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/health_daily_metric.dart';
import '../../domain/repositories/health_metrics_repository.dart';
import '../datasources/health_metrics_remote_datasource.dart';
import '../models/health_daily_metric_model.dart';

/// Repository implementation mapping `/health/daily` API calls into domain results.
class HealthMetricsRepositoryImpl implements HealthMetricsRepository {
  const HealthMetricsRepositoryImpl(this._remoteDataSource);

  final HealthMetricsRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, HealthDailyMetric>> upsertDailyMetric(
    HealthDailyMetric metric, {
    required String timezone,
  }) async {
    try {
      final saved = await _remoteDataSource.upsertDailyMetric(
        HealthDailyMetricModel.fromEntity(metric),
        timezone: timezone,
      );
      return Right(saved.toEntity());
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
  Future<Either<Failure, HealthDailyMetric?>> getDailyMetric(
    DateTime localDate, {
    required String timezone,
  }) async {
    try {
      final dateStr =
          '${localDate.year.toString().padLeft(4, '0')}-'
          '${localDate.month.toString().padLeft(2, '0')}-'
          '${localDate.day.toString().padLeft(2, '0')}';
      final model = await _remoteDataSource.getDailyMetric(
        dateStr,
        timezone: timezone,
      );
      return Right(model?.toEntity());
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
