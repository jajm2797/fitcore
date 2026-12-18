import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/meal_schedule.dart';

/// Domain repository contract for user meal schedules.
abstract interface class MealScheduleRepository {
  Future<Either<Failure, List<MealSchedule>>> getMealSchedules();

  Future<Either<Failure, List<MealSchedule>>> saveMealSchedules(
    List<MealSchedule> schedules,
  );
}
