import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/meal_schedule.dart';
import '../../domain/repositories/meal_schedule_repository.dart';
import '../datasources/sprint11_nutrition_remote_datasource.dart';

class MealScheduleRepositoryImpl implements MealScheduleRepository {
  const MealScheduleRepositoryImpl(this._remote);

  final Sprint11NutritionRemoteDataSource _remote;

  @override
  Future<Either<Failure, List<MealSchedule>>> getMealSchedules() async {
    try {
      final models = await _remote.getMealSchedules();
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudieron cargar los horarios de comida.'),
      );
    }
  }

  @override
  Future<Either<Failure, List<MealSchedule>>> saveMealSchedules(
    List<MealSchedule> schedules,
  ) async {
    try {
      final models = await _remote.saveMealSchedules(schedules);
      return Right(models.map((m) => m.toEntity()).toList(growable: false));
    } on UnauthorizedException catch (e) {
      return Left(UnauthorizedFailure(e.message));
    } on ApiException catch (e) {
      if (e.statusCode == 400 || e.code == 'validation_error') {
        return Left(ValidationFailure(e.message));
      }
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(
        ServerFailure('No se pudieron guardar los horarios de comida.'),
      );
    }
  }
}
