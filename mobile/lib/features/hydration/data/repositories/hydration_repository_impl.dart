import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/hydration_log.dart';
import '../../domain/repositories/hydration_repository.dart';
import '../datasources/hydration_remote_datasource.dart';

/// Repository implementation mapping hydration API calls into [Failure] or [HydrationLog].
class HydrationRepositoryImpl implements HydrationRepository {
  const HydrationRepositoryImpl(this._remoteDataSource);

  final HydrationRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, HydrationLog>> logWater({
    required int amountMl,
  }) async {
    try {
      final model = await _remoteDataSource.logWater(amountMl: amountMl);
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
