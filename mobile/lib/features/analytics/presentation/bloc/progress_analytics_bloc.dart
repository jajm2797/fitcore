import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/analytics_entities.dart';
import '../../domain/usecases/get_progress_analytics_usecase.dart';
import '../../domain/usecases/get_weekly_adherence_usecase.dart';

// --- Events ---

sealed class ProgressAnalyticsEvent extends Equatable {
  const ProgressAnalyticsEvent();

  @override
  List<Object?> get props => [];
}

final class ProgressAnalyticsLoadRequested extends ProgressAnalyticsEvent {
  const ProgressAnalyticsLoadRequested({
    this.range,
    this.silent = false,
    this.completer,
  });

  final AnalyticsRange? range;
  final bool silent;
  final Completer<void>? completer;

  @override
  List<Object?> get props => [range, silent];
}

// --- State ---

class ProgressAnalyticsState extends Equatable {
  const ProgressAnalyticsState({
    this.selectedRange = AnalyticsRange.d30,
    this.analytics = const ProgressAnalytics.empty(),
    this.weeklyAdherence,
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
  });

  final AnalyticsRange selectedRange;
  final ProgressAnalytics analytics;
  final WeeklyAdherenceReport? weeklyAdherence;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  ProgressAnalyticsState copyWith({
    AnalyticsRange? selectedRange,
    ProgressAnalytics? analytics,
    WeeklyAdherenceReport? weeklyAdherence,
    bool? isLoading,
    bool? isRefreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProgressAnalyticsState(
      selectedRange: selectedRange ?? this.selectedRange,
      analytics: analytics ?? this.analytics,
      weeklyAdherence: weeklyAdherence ?? this.weeklyAdherence,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        selectedRange,
        analytics,
        weeklyAdherence,
        isLoading,
        isRefreshing,
        errorMessage,
      ];
}

/// Manages progress analytics state and range filtering (`7D`, `14D`, `30D`, `90D`).
class ProgressAnalyticsBloc
    extends Bloc<ProgressAnalyticsEvent, ProgressAnalyticsState> {
  ProgressAnalyticsBloc({
    required GetProgressAnalyticsUseCase getProgressAnalytics,
    GetWeeklyAdherenceUseCase? getWeeklyAdherence,
  })  : _getProgressAnalytics = getProgressAnalytics,
        _getWeeklyAdherence = getWeeklyAdherence,
        super(const ProgressAnalyticsState(isLoading: true)) {
    on<ProgressAnalyticsLoadRequested>(_onLoadRequested);
  }

  final GetProgressAnalyticsUseCase _getProgressAnalytics;
  final GetWeeklyAdherenceUseCase? _getWeeklyAdherence;

  Future<void> _onLoadRequested(
    ProgressAnalyticsLoadRequested event,
    Emitter<ProgressAnalyticsState> emit,
  ) async {
    try {
      final targetRange = event.range ?? state.selectedRange;
      if (!event.silent) {
        emit(
          state.copyWith(
            selectedRange: targetRange,
            isLoading: true,
            isRefreshing: false,
            clearError: true,
          ),
        );
      } else {
        emit(
          state.copyWith(
            selectedRange: targetRange,
            isRefreshing: true,
            clearError: true,
          ),
        );
      }

      final progressFuture = _getProgressAnalytics(range: targetRange);
      final adherenceFuture = _getWeeklyAdherence?.call();

      final result = await progressFuture;
      final adherenceResult =
          adherenceFuture != null ? await adherenceFuture : null;
      final adherence = adherenceResult?.fold<WeeklyAdherenceReport?>(
        (_) => state.weeklyAdherence,
        (report) => report,
      );

      result.fold(
        (failure) => emit(
          state.copyWith(
            weeklyAdherence: adherence,
            isLoading: false,
            isRefreshing: false,
            errorMessage: failure.message,
          ),
        ),
        (analytics) => emit(
          state.copyWith(
            analytics: analytics,
            weeklyAdherence: adherence,
            isLoading: false,
            isRefreshing: false,
            clearError: true,
          ),
        ),
      );
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }
}
