import 'package:equatable/equatable.dart';

/// User preferences for smart hydration reminders.
class WaterReminder extends Equatable {
  const WaterReminder({
    required this.userId,
    required this.startMinute,
    required this.endMinute,
    required this.intervalMinutes,
    required this.isEnabled,
    this.updatedAt,
  });

  const WaterReminder.defaults({
    this.userId = '',
  })  : startMinute = 480,
        endMinute = 1260,
        intervalMinutes = 60,
        isEnabled = false,
        updatedAt = null;

  static const List<int> allowedIntervals = [30, 45, 60, 90, 120, 180];

  final String userId;
  final int startMinute;
  final int endMinute;
  final int intervalMinutes;
  final bool isEnabled;
  final DateTime? updatedAt;

  /// Returns all minute-of-day slots within [startMinute, endMinute] stepped by [intervalMinutes].
  List<int> scheduledMinutes() {
    if (intervalMinutes <= 0 || endMinute <= startMinute) {
      return const [];
    }
    final slots = <int>[];
    for (var m = startMinute; m <= endMinute && m < 1440; m += intervalMinutes) {
      slots.add(m);
    }
    return slots;
  }

  static String formatMinute(int minute) {
    final clamped = minute.clamp(0, 1439);
    final h = (clamped ~/ 60).toString().padLeft(2, '0');
    final m = (clamped % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get startTimeFormatted => formatMinute(startMinute);
  String get endTimeFormatted => formatMinute(endMinute);

  WaterReminder copyWith({
    String? userId,
    int? startMinute,
    int? endMinute,
    int? intervalMinutes,
    bool? isEnabled,
    DateTime? updatedAt,
  }) {
    return WaterReminder(
      userId: userId ?? this.userId,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      isEnabled: isEnabled ?? this.isEnabled,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        userId,
        startMinute,
        endMinute,
        intervalMinutes,
        isEnabled,
        updatedAt,
      ];
}
