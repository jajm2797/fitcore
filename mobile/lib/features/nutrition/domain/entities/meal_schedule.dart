import 'package:equatable/equatable.dart';

import 'nutrition_entities.dart';

/// User-configured daily meal reminder schedule.
class MealSchedule extends Equatable {
  const MealSchedule({
    this.id = '',
    required this.mealType,
    required this.label,
    required this.scheduledTime,
    required this.enabled,
  });

  final String id;
  final MealType mealType;
  final String label;
  final String scheduledTime; // HH:MM (24h)
  final bool enabled;

  MealSchedule copyWith({
    String? id,
    MealType? mealType,
    String? label,
    String? scheduledTime,
    bool? enabled,
  }) {
    return MealSchedule(
      id: id ?? this.id,
      mealType: mealType ?? this.mealType,
      label: label ?? this.label,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      enabled: enabled ?? this.enabled,
    );
  }

  /// Default 4 meal schedules shown when the user has not saved any yet.
  static List<MealSchedule> defaultSchedules() => const [
        MealSchedule(
          mealType: MealType.breakfast,
          label: 'Desayuno',
          scheduledTime: '08:00',
          enabled: false,
        ),
        MealSchedule(
          mealType: MealType.lunch,
          label: 'Almuerzo',
          scheduledTime: '13:00',
          enabled: false,
        ),
        MealSchedule(
          mealType: MealType.snack,
          label: 'Merienda',
          scheduledTime: '16:30',
          enabled: false,
        ),
        MealSchedule(
          mealType: MealType.dinner,
          label: 'Cena',
          scheduledTime: '20:00',
          enabled: false,
        ),
      ];

  @override
  List<Object?> get props => [id, mealType, label, scheduledTime, enabled];
}
