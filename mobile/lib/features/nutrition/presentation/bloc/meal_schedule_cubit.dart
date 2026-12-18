import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/meal_schedule.dart';
import '../../domain/repositories/meal_schedule_repository.dart';
import '../../domain/services/meal_schedule_notification_service.dart';

enum MealScheduleStatus { initial, loading, loaded, saving, saved, error }

class MealScheduleState extends Equatable {
  const MealScheduleState({
    this.status = MealScheduleStatus.initial,
    this.schedules = const [],
    this.errorMessage,
  });

  final MealScheduleStatus status;
  final List<MealSchedule> schedules;
  final String? errorMessage;

  MealScheduleState copyWith({
    MealScheduleStatus? status,
    List<MealSchedule>? schedules,
    String? errorMessage,
  }) {
    return MealScheduleState(
      status: status ?? this.status,
      schedules: schedules ?? this.schedules,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, schedules, errorMessage];
}

/// Cubit managing user meal schedules and syncing local daily reminders.
class MealScheduleCubit extends Cubit<MealScheduleState> {
  MealScheduleCubit({
    required MealScheduleRepository repository,
    required MealScheduleNotificationService notificationService,
  })  : _repository = repository,
        _notificationService = notificationService,
        super(const MealScheduleState());

  final MealScheduleRepository _repository;
  final MealScheduleNotificationService _notificationService;

  Future<void> loadSchedules() async {
    emit(state.copyWith(status: MealScheduleStatus.loading, errorMessage: null));
    final result = await _repository.getMealSchedules();
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: MealScheduleStatus.error,
          schedules: state.schedules.isEmpty
              ? MealSchedule.defaultSchedules()
              : state.schedules,
          errorMessage: failure.message,
        ),
      ),
      (schedules) {
        final effective =
            schedules.isEmpty ? MealSchedule.defaultSchedules() : schedules;
        emit(
          state.copyWith(
            status: MealScheduleStatus.loaded,
            schedules: effective,
            errorMessage: null,
          ),
        );
      },
    );
  }

  void updateScheduleAt(int index, MealSchedule updated) {
    if (index < 0 || index >= state.schedules.length) return;
    final next = List<MealSchedule>.from(state.schedules);
    next[index] = updated;
    emit(
      state.copyWith(
        status: MealScheduleStatus.loaded,
        schedules: next,
        errorMessage: null,
      ),
    );
  }

  Future<void> saveSchedules() async {
    emit(state.copyWith(status: MealScheduleStatus.saving, errorMessage: null));
    final hasAnyEnabled = state.schedules.any((s) => s.enabled);
    if (hasAnyEnabled) {
      await _notificationService.requestPermissions();
    }
    final result = await _repository.saveMealSchedules(state.schedules);
    await result.fold(
      (failure) async {
        emit(
          state.copyWith(
            status: MealScheduleStatus.error,
            errorMessage: failure.message,
          ),
        );
      },
      (saved) async {
        final effective =
            saved.isEmpty ? MealSchedule.defaultSchedules() : saved;
        await _notificationService.syncSchedules(effective);
        emit(
          state.copyWith(
            status: MealScheduleStatus.saved,
            schedules: effective,
            errorMessage: null,
          ),
        );
      },
    );
  }
}
