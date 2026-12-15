import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/water_reminder.dart';
import '../../domain/repositories/water_reminder_repository.dart';
import '../datasources/water_reminder_remote_datasource.dart';

/// Repository implementation for hydration reminder preferences.
class WaterReminderRepositoryImpl implements WaterReminderRepository {
  const WaterReminderRepositoryImpl(this._remoteDataSource);

  final WaterReminderRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, WaterReminder>> getReminder() async {
    try {
      final model = await _remoteDataSource.getReminder();
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudieron cargar los recordatorios'),
      );
    }
  }

  @override
  Future<Either<Failure, WaterReminder>> upsertReminder(
    UpsertWaterReminderParams params,
  ) async {
    try {
      final model = await _remoteDataSource.upsertReminder(params);
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } on DioException catch (e) {
      return Left(_mapDioFailure(e));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudieron guardar los recordatorios'),
      );
    }
  }

  Failure _mapDioFailure(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? serverMsg;
    if (data is Map<String, dynamic>) {
      final err = data['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        serverMsg = err['message'] as String;
      }
    }
    if (status == 400 || status == 422) {
      return ValidationFailure(serverMsg ?? 'Ventana horaria inválida');
    }
    if (status == 401) {
      return UnauthorizedFailure(serverMsg ?? 'Sesión expirada');
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const NetworkFailure('Sin conexión con el servidor');
    }
    return ServerFailure(serverMsg ?? 'Error del servidor');
  }
}
