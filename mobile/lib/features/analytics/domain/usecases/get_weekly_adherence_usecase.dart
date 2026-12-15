import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../entities/analytics_entities.dart';
import '../repositories/analytics_repository.dart';

/// Fetches the 7-day adherence summary and 14-day plateau status in the user's local timezone.
class GetWeeklyAdherenceUseCase {
  const GetWeeklyAdherenceUseCase(this._repository, this._timezoneProvider);

  final AnalyticsRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, WeeklyAdherenceReport>> call({String? tz}) async {
    final resolvedTz = tz ?? await _timezoneProvider.getLocalTimezone();
    return _repository.getWeeklyAdherence(tz: resolvedTz);
  }
}
