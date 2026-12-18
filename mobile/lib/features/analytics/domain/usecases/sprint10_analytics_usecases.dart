import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/analytics_entities.dart';
import '../repositories/analytics_extras_repository.dart';

/// Fetches daily adherence ring classifications for a date range.
class GetCalendarUseCase {
  const GetCalendarUseCase(this._repository);

  final AnalyticsExtrasRepository _repository;

  Future<Either<Failure, CalendarRangeSummary>> call({
    required String start,
    required String end,
    int? tzOffsetMinutes,
  }) {
    return _repository.getCalendar(
      start: start,
      end: end,
      tzOffsetMinutes:
          tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
    );
  }
}

/// Fetches real streak counts, current-week activity dots, and milestone badges.
class GetMilestonesUseCase {
  const GetMilestonesUseCase(this._repository);

  final AnalyticsExtrasRepository _repository;

  Future<Either<Failure, MilestonesReport>> call({int? tzOffsetMinutes}) {
    return _repository.getMilestones(
      tzOffsetMinutes:
          tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
    );
  }
}

/// Lists metadata for locally stored private progress photos.
class ListProgressPhotosUseCase {
  const ListProgressPhotosUseCase(this._repository);

  final AnalyticsExtrasRepository _repository;

  Future<Either<Failure, List<ProgressPhoto>>> call() {
    return _repository.listProgressPhotos();
  }
}

/// Persists metadata for a locally stored private progress photo.
class CreateProgressPhotoUseCase {
  const CreateProgressPhotoUseCase(this._repository);

  final AnalyticsExtrasRepository _repository;

  Future<Either<Failure, ProgressPhoto>> call({
    required String fileName,
    required ProgressPhotoCategory category,
    double? weightKgSnapshot,
    DateTime? takenAt,
  }) {
    return _repository.createProgressPhoto(
      fileName: fileName,
      category: category,
      weightKgSnapshot: weightKgSnapshot,
      takenAt: takenAt,
    );
  }
}

/// Deletes metadata for a locally stored private progress photo.
class DeleteProgressPhotoUseCase {
  const DeleteProgressPhotoUseCase(this._repository);

  final AnalyticsExtrasRepository _repository;

  Future<Either<Failure, void>> call(String photoId) {
    return _repository.deleteProgressPhoto(photoId);
  }
}
