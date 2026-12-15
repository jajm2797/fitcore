import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/activity_entities.dart';
import '../../domain/repositories/activities_repository.dart';
import '../../domain/usecases/activities_usecases.dart';

// --- Events ---

sealed class DailyActivitiesEvent extends Equatable {
  const DailyActivitiesEvent();

  @override
  List<Object?> get props => [];
}

final class DailyActivitiesLoadRequested extends DailyActivitiesEvent {
  const DailyActivitiesLoadRequested({this.silent = false});

  final bool silent;

  @override
  List<Object?> get props => [silent];
}

final class DailyActivitySubmitted extends DailyActivitiesEvent {
  const DailyActivitySubmitted(this.params, {this.resultCompleter});

  final LogActivityParams params;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [params];
}

final class DailyActivityDeleted extends DailyActivitiesEvent {
  const DailyActivityDeleted(this.activityId, {this.resultCompleter});

  final String activityId;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [activityId];
}

// --- State ---

class DailyActivitiesState extends Equatable {
  const DailyActivitiesState({
    this.summary = const DailyActivitySummary.empty(),
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final DailyActivitySummary summary;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  DailyActivitiesState copyWith({
    DailyActivitySummary? summary,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    String? feedbackMessage,
    bool clearError = false,
    bool clearFeedback = false,
  }) {
    return DailyActivitiesState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => [
        summary,
        isLoading,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

/// Manages daily workout and activity logs on the dashboard.
class DailyActivitiesBloc
    extends Bloc<DailyActivitiesEvent, DailyActivitiesState> {
  DailyActivitiesBloc({
    required GetDailyActivitiesUseCase getDailyActivities,
    required LogActivityUseCase logActivity,
    required DeleteActivityUseCase deleteActivity,
  })  : _getDailyActivities = getDailyActivities,
        _logActivity = logActivity,
        _deleteActivity = deleteActivity,
        super(const DailyActivitiesState(isLoading: true)) {
    on<DailyActivitiesLoadRequested>(_onLoadRequested);
    on<DailyActivitySubmitted>(_onSubmitted);
    on<DailyActivityDeleted>(_onDeleted);
  }

  final GetDailyActivitiesUseCase _getDailyActivities;
  final LogActivityUseCase _logActivity;
  final DeleteActivityUseCase _deleteActivity;

  Future<void> _onLoadRequested(
    DailyActivitiesLoadRequested event,
    Emitter<DailyActivitiesState> emit,
  ) async {
    if (!event.silent) {
      emit(
        state.copyWith(
          isLoading: true,
          clearError: true,
          clearFeedback: true,
        ),
      );
    } else {
      emit(state.copyWith(clearError: true, clearFeedback: true));
    }

    final result = await _getDailyActivities();
    result.fold(
      (failure) => emit(
        state.copyWith(
          isLoading: false,
          errorMessage: failure.message,
        ),
      ),
      (summary) => emit(
        state.copyWith(
          summary: summary,
          isLoading: false,
          clearError: true,
        ),
      ),
    );
  }

  Future<void> _onSubmitted(
    DailyActivitySubmitted event,
    Emitter<DailyActivitiesState> emit,
  ) async {
    emit(
      state.copyWith(
        isMutating: true,
        clearError: true,
        clearFeedback: true,
      ),
    );

    final createResult = await _logActivity(event.params);
    final created = createResult.fold<ActivityLog?>(
      (failure) {
        emit(
          state.copyWith(
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
        if (event.resultCompleter != null &&
            !event.resultCompleter!.isCompleted) {
          event.resultCompleter!.complete(false);
        }
        return null;
      },
      (entry) => entry,
    );
    if (created == null) return;

    final updatedList = [created, ...state.summary.activities];
    final updatedSummary = DailyActivitySummary(
      date: state.summary.date,
      totalCaloriesBurned:
          state.summary.totalCaloriesBurned + created.caloriesBurned,
      totalDurationMinutes:
          state.summary.totalDurationMinutes + created.durationMinutes,
      activities: updatedList,
    );

    emit(
      state.copyWith(
        summary: updatedSummary,
        isMutating: false,
        feedbackMessage: 'Actividad registrada correctamente',
      ),
    );
    if (event.resultCompleter != null && !event.resultCompleter!.isCompleted) {
      event.resultCompleter!.complete(true);
    }
  }

  Future<void> _onDeleted(
    DailyActivityDeleted event,
    Emitter<DailyActivitiesState> emit,
  ) async {
    emit(
      state.copyWith(
        isMutating: true,
        clearError: true,
        clearFeedback: true,
      ),
    );

    final result = await _deleteActivity(event.activityId);
    final deleted = result.fold(
      (failure) {
        emit(
          state.copyWith(
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
        if (event.resultCompleter != null &&
            !event.resultCompleter!.isCompleted) {
          event.resultCompleter!.complete(false);
        }
        return false;
      },
      (_) => true,
    );
    if (!deleted) return;

    final remaining = state.summary.activities
        .where((a) => a.id != event.activityId)
        .toList(growable: false);
    final totalBurned = remaining.fold<double>(
      0,
      (sum, a) => sum + a.caloriesBurned,
    );
    final totalDuration = remaining.fold<int>(
      0,
      (sum, a) => sum + a.durationMinutes,
    );

    emit(
      state.copyWith(
        summary: DailyActivitySummary(
          date: state.summary.date,
          totalCaloriesBurned: totalBurned,
          totalDurationMinutes: totalDuration,
          activities: remaining,
        ),
        isMutating: false,
        feedbackMessage: 'Actividad eliminada',
      ),
    );
    if (event.resultCompleter != null && !event.resultCompleter!.isCompleted) {
      event.resultCompleter!.complete(true);
    }
  }
}
