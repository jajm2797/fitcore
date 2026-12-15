import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/water_reminder.dart';

/// Input parameters for updating hydration reminder preferences.
class UpsertWaterReminderParams extends Equatable {
  const UpsertWaterReminderParams({
    required this.startMinute,
    required this.endMinute,
    required this.intervalMinutes,
    required this.isEnabled,
  });

  final int startMinute;
  final int endMinute;
  final int intervalMinutes;
  final bool isEnabled;

  @override
  List<Object?> get props => [
        startMinute,
        endMinute,
        intervalMinutes,
        isEnabled,
      ];
}

/// Domain repository contract for hydration reminder preferences.
abstract interface class WaterReminderRepository {
  Future<Either<Failure, WaterReminder>> getReminder();
  Future<Either<Failure, WaterReminder>> upsertReminder(
    UpsertWaterReminderParams params,
  );
}
