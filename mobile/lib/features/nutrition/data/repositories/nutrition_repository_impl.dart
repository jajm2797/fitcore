import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/repositories/nutrition_repository.dart';
import '../datasources/nutrition_remote_datasource.dart';

/// Repository implementation mapping nutrition API calls into [Failure] or domain entities.
class NutritionRepositoryImpl implements NutritionRepository {
  const NutritionRepositoryImpl(this._remoteDataSource);

  final NutritionRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    try {
      final model = await _remoteDataSource.getDailyIntake(date: date, tz: tz);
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
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) async {
    try {
      final model = await _remoteDataSource.logMeal(params);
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
  Future<Either<Failure, void>> deleteMeal(String mealId) async {
    try {
      await _remoteDataSource.deleteMeal(mealId);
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

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async {
    try {
      final model = await _remoteDataSource.estimateMealPhoto(
        filePath: filePath,
        hint: hint,
      );
      return Right(model.toEntity());
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.statusCode == 503 || e.code == 'ai_service_unavailable') {
        return const Left(
          ServerFailure(
            'El análisis con IA no está disponible en este momento. Puedes registrar tu comida manualmente.',
          ),
        );
      }
      return Left(_mapApiFailure(e));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async {
    try {
      final models = await _remoteDataSource.copyMealsFromDate(
        sourceDate: sourceDate,
        targetDate: targetDate,
        tzOffsetMinutes: tzOffsetMinutes,
        mealType: mealType?.apiValue,
      );
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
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
    if (e.statusCode == 400 ||
        e.statusCode == 413 ||
        e.code == 'validation_error' ||
        e.code == 'unsupported_media_type' ||
        e.code == 'payload_too_large') {
      return ValidationFailure(e.message);
    }
    return ServerFailure(e.message);
  }
}
