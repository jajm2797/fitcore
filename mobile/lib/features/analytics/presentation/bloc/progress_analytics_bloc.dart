import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/analytics_entities.dart';
import '../../domain/usecases/get_progress_analytics_usecase.dart';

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
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
  });

  final AnalyticsRange selectedRange;
  final ProgressAnalytics analytics;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  ProgressAnalyticsState copyWith({
    AnalyticsRange? selectedRange,
    ProgressAnalytics? analytics,
    bool? isLoading,
    bool? isRefreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProgressAnalyticsState(
      selectedRange: selectedRange ?? this.selectedRange,
      analytics: analytics ?? this.analytics,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        selectedRange,
        analytics,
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
  })  : _getProgressAnalytics = getProgressAnalytics,
        super(const ProgressAnalyticsState(isLoading: true)) {
    on<ProgressAnalyticsLoadRequested>(_onLoadRequested);
  }

  final GetProgressAnalyticsUseCase _getProgressAnalytics;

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

      final result = await _getProgressAnalytics(range: targetRange);
      result.fold(
        (failure) => emit(
          state.copyWith(
            isLoading: false,
            isRefreshing: false,
            errorMessage: failure.message,
          ),
        ),
        (analytics) => emit(
          state.copyWith(
            analytics: analytics,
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
