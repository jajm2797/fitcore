import '../../domain/entities/water_reminder.dart';

/// Data transfer model for [WaterReminder].
class WaterReminderModel {
  const WaterReminderModel({
    required this.userId,
    required this.startMinute,
    required this.endMinute,
    required this.intervalMinutes,
    required this.isEnabled,
    this.updatedAt,
  });

  factory WaterReminderModel.fromJson(Map<String, dynamic> json) {
    return WaterReminderModel(
      userId: json['user_id'] as String? ?? '',
      startMinute: (json['start_minute'] as num?)?.toInt() ?? 480,
      endMinute: (json['end_minute'] as num?)?.toInt() ?? 1260,
      intervalMinutes: (json['interval_minutes'] as num?)?.toInt() ?? 60,
      isEnabled: json['is_enabled'] as bool? ?? false,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  final String userId;
  final int startMinute;
  final int endMinute;
  final int intervalMinutes;
  final bool isEnabled;
  final DateTime? updatedAt;

  WaterReminder toEntity() {
    return WaterReminder(
      userId: userId,
      startMinute: startMinute,
      endMinute: endMinute,
      intervalMinutes: intervalMinutes,
      isEnabled: isEnabled,
      updatedAt: updatedAt,
    );
  }
}
