import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/water_reminder.dart';
import '../../domain/repositories/water_reminder_repository.dart';
import '../../domain/services/water_reminder_scheduler.dart';
import '../../domain/usecases/water_reminder_usecases.dart';

sealed class WaterReminderEvent extends Equatable {
  const WaterReminderEvent();

  @override
  List<Object?> get props => [];
}

final class WaterReminderLoadRequested extends WaterReminderEvent {
  const WaterReminderLoadRequested({
    required this.consumedMl,
    required this.targetMl,
  });

  final int consumedMl;
  final int targetMl;

  @override
  List<Object?> get props => [consumedMl, targetMl];
}

final class WaterReminderSaved extends WaterReminderEvent {
  const WaterReminderSaved({
    required this.params,
    required this.consumedMl,
    required this.targetMl,
  });

  final UpsertWaterReminderParams params;
  final int consumedMl;
  final int targetMl;

  @override
  List<Object?> get props => [params, consumedMl, targetMl];
}

final class WaterReminderHydrationProgressChanged extends WaterReminderEvent {
  const WaterReminderHydrationProgressChanged({
    required this.consumedMl,
    required this.targetMl,
  });

  final int consumedMl;
  final int targetMl;

  @override
  List<Object?> get props => [consumedMl, targetMl];
}

final class WaterReminderPermissionRequested extends WaterReminderEvent {
  const WaterReminderPermissionRequested();
}

class WaterReminderState extends Equatable {
  const WaterReminderState({
    this.reminder = const WaterReminder.defaults(),
    this.isLoading = false,
    this.isSaving = false,
    this.savedSuccess = false,
    this.permissionDenied = false,
    this.errorMessage,
  });

  final WaterReminder reminder;
  final bool isLoading;
  final bool isSaving;
  final bool savedSuccess;
  final bool permissionDenied;
  final String? errorMessage;

  WaterReminderState copyWith({
    WaterReminder? reminder,
    bool? isLoading,
    bool? isSaving,
    bool? savedSuccess,
    bool? permissionDenied,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WaterReminderState(
      reminder: reminder ?? this.reminder,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      savedSuccess: savedSuccess ?? this.savedSuccess,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        reminder,
        isLoading,
        isSaving,
        savedSuccess,
        permissionDenied,
        errorMessage,
      ];
}

/// Manages hydration reminder preferences and local notification scheduling.
class WaterReminderBloc extends Bloc<WaterReminderEvent, WaterReminderState> {
  WaterReminderBloc({
    required GetWaterReminderUseCase getReminder,
    required UpsertWaterReminderUseCase upsertReminder,
    required WaterReminderScheduler scheduler,
  })  : _getReminder = getReminder,
        _upsertReminder = upsertReminder,
        _scheduler = scheduler,
        super(const WaterReminderState()) {
    on<WaterReminderLoadRequested>(_onLoadRequested);
    on<WaterReminderSaved>(_onSaved);
    on<WaterReminderHydrationProgressChanged>(_onHydrationProgressChanged);
    on<WaterReminderPermissionRequested>(_onPermissionRequested);
  }

  final GetWaterReminderUseCase _getReminder;
  final UpsertWaterReminderUseCase _upsertReminder;
  final WaterReminderScheduler _scheduler;

  bool _hasProgressUpdate = false;
  int _latestConsumedMl = 0;
  int _latestTargetMl = 2000;

  Future<void> _onLoadRequested(
    WaterReminderLoadRequested event,
    Emitter<WaterReminderState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, savedSuccess: false, clearError: true));
    final result = await _getReminder();
    await result.fold(
      (f) async => emit(
        state.copyWith(isLoading: false, errorMessage: f.message),
      ),
      (reminder) async {
        final consumed = _hasProgressUpdate ? _latestConsumedMl : event.consumedMl;
        final target = _hasProgressUpdate ? _latestTargetMl : event.targetMl;
        await _scheduler.syncSchedule(
          reminder: reminder,
          consumedMl: consumed,
          targetMl: target,
        );
        emit(state.copyWith(isLoading: false, reminder: reminder));
      },
    );
  }

  Future<void> _onSaved(
    WaterReminderSaved event,
    Emitter<WaterReminderState> emit,
  ) async {
    emit(
      state.copyWith(
        isSaving: true,
        savedSuccess: false,
        permissionDenied: false,
        clearError: true,
      ),
    );

    var permissionDenied = false;
    if (event.params.isEnabled) {
      final granted = await _scheduler.requestPermissions();
      permissionDenied = !granted;
    }

    final result = await _upsertReminder(event.params);
    await result.fold(
      (f) async => emit(
        state.copyWith(
          isSaving: false,
          permissionDenied: permissionDenied,
          errorMessage: f.message,
        ),
      ),
      (updated) async {
        await _scheduler.syncSchedule(
          reminder: updated,
          consumedMl: event.consumedMl,
          targetMl: event.targetMl,
        );
        emit(
          state.copyWith(
            isSaving: false,
            reminder: updated,
            savedSuccess: true,
            permissionDenied: permissionDenied,
          ),
        );
      },
    );
  }

  Future<void> _onPermissionRequested(
    WaterReminderPermissionRequested event,
    Emitter<WaterReminderState> emit,
  ) async {
    final granted = await _scheduler.requestPermissions();
    emit(state.copyWith(permissionDenied: !granted));
  }

  Future<void> _onHydrationProgressChanged(
    WaterReminderHydrationProgressChanged event,
    Emitter<WaterReminderState> emit,
  ) async {
    _hasProgressUpdate = true;
    _latestConsumedMl = event.consumedMl;
    _latestTargetMl = event.targetMl;
    await _scheduler.syncSchedule(
      reminder: state.reminder,
      consumedMl: event.consumedMl,
      targetMl: event.targetMl,
    );
  }
}
