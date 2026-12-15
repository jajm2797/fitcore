import 'package:dio/dio.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/repositories/water_reminder_repository.dart';
import '../models/water_reminder_model.dart';

/// Remote data source for hydration reminder preferences.
abstract interface class WaterReminderRemoteDataSource {
  Future<WaterReminderModel> getReminder();
  Future<WaterReminderModel> upsertReminder(UpsertWaterReminderParams params);
}

/// Dio-backed implementation of [WaterReminderRemoteDataSource].
class DioWaterReminderRemoteDataSource
    implements WaterReminderRemoteDataSource {
  const DioWaterReminderRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<WaterReminderModel> getReminder() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/hydration/reminders',
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Invalid response fetching water reminders');
    }
    return WaterReminderModel.fromJson(data);
  }

  @override
  Future<WaterReminderModel> upsertReminder(
    UpsertWaterReminderParams params,
  ) async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/hydration/reminders',
      data: <String, dynamic>{
        'start_minute': params.startMinute,
        'end_minute': params.endMinute,
        'interval_minutes': params.intervalMinutes,
        'is_enabled': params.isEnabled,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Invalid response updating water reminders');
    }
    return WaterReminderModel.fromJson(data);
  }
}
