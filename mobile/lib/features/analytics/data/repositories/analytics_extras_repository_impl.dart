import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/analytics_entities.dart';
import '../../domain/repositories/analytics_extras_repository.dart';
import '../datasources/analytics_extras_remote_datasource.dart';

/// Repository implementation for Sprint 10 calendar rings, milestones, and progress photos.
class AnalyticsExtrasRepositoryImpl implements AnalyticsExtrasRepository {
  const AnalyticsExtrasRepositoryImpl(this._remote);

  final AnalyticsExtrasRemoteDataSource _remote;

  @override
  Future<Either<Failure, CalendarRangeSummary>> getCalendar({
    required String start,
    required String end,
    required int tzOffsetMinutes,
  }) async {
    try {
      final model = await _remote.getCalendar(
        start: start,
        end: end,
        tzOffsetMinutes: tzOffsetMinutes,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on DioException {
      return const Left(NetworkFailure('Sin conexión con el servidor.'));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo cargar el calendario.'));
    }
  }

  @override
  Future<Either<Failure, MilestonesReport>> getMilestones({
    required int tzOffsetMinutes,
  }) async {
    try {
      final model = await _remote.getMilestones(
        tzOffsetMinutes: tzOffsetMinutes,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on DioException {
      return const Left(NetworkFailure('Sin conexión con el servidor.'));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudieron cargar los hitos.'));
    }
  }

  @override
  Future<Either<Failure, List<ProgressPhoto>>> listProgressPhotos() async {
    try {
      final models = await _remote.listProgressPhotos();
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on DioException {
      return const Left(NetworkFailure('Sin conexión con el servidor.'));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudieron cargar las fotos.'));
    }
  }

  @override
  Future<Either<Failure, ProgressPhoto>> createProgressPhoto({
    required String fileName,
    required ProgressPhotoCategory category,
    double? weightKgSnapshot,
    DateTime? takenAt,
  }) async {
    try {
      final model = await _remote.createProgressPhoto(
        fileName: fileName,
        category: category,
        weightKgSnapshot: weightKgSnapshot,
        takenAt: takenAt,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on DioException {
      return const Left(NetworkFailure('Sin conexión con el servidor.'));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo guardar la foto.'));
    }
  }

  @override
  Future<Either<Failure, void>> deleteProgressPhoto(String photoId) async {
    try {
      await _remote.deleteProgressPhoto(photoId);
      return const Right(null);
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on DioException {
      return const Left(NetworkFailure('Sin conexión con el servidor.'));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure('No se pudo eliminar la foto.'));
    }
  }
}
