import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/utils/timezone_provider.dart';
import '../entities/analytics_entities.dart';
import '../repositories/analytics_repository.dart';

/// Fetches weight trends and daily calorie adherence in the user's local timezone.
class GetProgressAnalyticsUseCase {
  const GetProgressAnalyticsUseCase(this._repository, this._timezoneProvider);

  final AnalyticsRepository _repository;
  final TimezoneProvider _timezoneProvider;

  Future<Either<Failure, ProgressAnalytics>> call({
    required AnalyticsRange range,
    String? tz,
  }) async {
    final resolvedTz = tz ?? await _timezoneProvider.getLocalTimezone();
    return _repository.getProgress(days: range.days, tz: resolvedTz);
  }
}
