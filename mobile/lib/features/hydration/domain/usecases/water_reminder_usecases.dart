import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/water_reminder.dart';
import '../repositories/water_reminder_repository.dart';

/// Fetches the user's hydration reminder preferences.
class GetWaterReminderUseCase {
  const GetWaterReminderUseCase(this._repository);

  final WaterReminderRepository _repository;

  Future<Either<Failure, WaterReminder>> call() {
    return _repository.getReminder();
  }
}

/// Updates the user's hydration reminder preferences.
class UpsertWaterReminderUseCase {
  const UpsertWaterReminderUseCase(this._repository);

  final WaterReminderRepository _repository;

  Future<Either<Failure, WaterReminder>> call(UpsertWaterReminderParams params) {
    return _repository.upsertReminder(params);
  }
}
