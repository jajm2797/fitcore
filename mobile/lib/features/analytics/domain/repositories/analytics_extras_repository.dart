import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/analytics_entities.dart';

/// Repository contract for Sprint 10 calendar rings, milestones, and private progress photo metadata.
abstract interface class AnalyticsExtrasRepository {
  Future<Either<Failure, CalendarRangeSummary>> getCalendar({
    required String start,
    required String end,
    required int tzOffsetMinutes,
  });

  Future<Either<Failure, MilestonesReport>> getMilestones({
    required int tzOffsetMinutes,
  });

  Future<Either<Failure, List<ProgressPhoto>>> listProgressPhotos();

  Future<Either<Failure, ProgressPhoto>> createProgressPhoto({
    required String fileName,
    required ProgressPhotoCategory category,
    double? weightKgSnapshot,
    DateTime? takenAt,
  });

  Future<Either<Failure, void>> deleteProgressPhoto(String photoId);
}
