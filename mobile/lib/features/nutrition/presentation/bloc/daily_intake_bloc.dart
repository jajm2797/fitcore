import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../hydration/domain/usecases/log_water_usecase.dart';
import '../../domain/entities/nutrition_entities.dart';
import '../../domain/usecases/nutrition_usecases.dart';

// --- Events ---

sealed class DailyIntakeEvent extends Equatable {
  const DailyIntakeEvent();

  @override
  List<Object?> get props => [];
}

final class DailyIntakeLoadRequested extends DailyIntakeEvent {
  const DailyIntakeLoadRequested({this.silent = false, this.date});

  final bool silent;
  final String? date;

  @override
  List<Object?> get props => [silent, date];
}

final class DailyIntakeHydrationAdded extends DailyIntakeEvent {
  const DailyIntakeHydrationAdded(this.amountMl);

  final int amountMl;

  @override
  List<Object?> get props => [amountMl];
}

final class DailyIntakeMealDeleted extends DailyIntakeEvent {
  const DailyIntakeMealDeleted(this.mealId, {this.resultCompleter});

  final String mealId;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [mealId];
}

// --- State ---

class DailyIntakeState extends Equatable {
  const DailyIntakeState({
    this.summary = const DailyIntakeSummary.empty(),
    this.selectedDate,
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final DailyIntakeSummary summary;
  final String? selectedDate;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  DailyIntakeState copyWith({
    DailyIntakeSummary? summary,
    String? selectedDate,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    String? feedbackMessage,
    bool clearError = false,
    bool clearFeedback = false,
  }) {
    return DailyIntakeState(
      summary: summary ?? this.summary,
      selectedDate: selectedDate ?? this.selectedDate,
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
        selectedDate,
        isLoading,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

/// Manages daily nutrition and hydration summary state on the dashboard.
class DailyIntakeBloc extends Bloc<DailyIntakeEvent, DailyIntakeState> {
  DailyIntakeBloc({
    required GetDailyIntakeUseCase getDailyIntake,
    required LogWaterUseCase logWater,
    required DeleteMealUseCase deleteMeal,
  })  : _getDailyIntake = getDailyIntake,
        _logWater = logWater,
        _deleteMeal = deleteMeal,
        super(const DailyIntakeState(isLoading: true)) {
    on<DailyIntakeLoadRequested>(_onLoadRequested);
    on<DailyIntakeHydrationAdded>(_onHydrationAdded);
    on<DailyIntakeMealDeleted>(_onMealDeleted);
  }

  final GetDailyIntakeUseCase _getDailyIntake;
  final LogWaterUseCase _logWater;
  final DeleteMealUseCase _deleteMeal;

  Future<void> _onLoadRequested(
    DailyIntakeLoadRequested event,
    Emitter<DailyIntakeState> emit,
  ) async {
    final targetDate = event.date ?? state.selectedDate;
    if (!event.silent) {
      emit(
        state.copyWith(
          selectedDate: targetDate,
          isLoading: true,
          clearError: true,
          clearFeedback: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          selectedDate: targetDate,
          clearError: true,
          clearFeedback: true,
        ),
      );
    }

    final result = await _getDailyIntake(date: targetDate);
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

  Future<void> _onHydrationAdded(
    DailyIntakeHydrationAdded event,
    Emitter<DailyIntakeState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true, clearFeedback: true));
    final result = await _logWater(amountMl: event.amountMl);
    await result.fold(
      (failure) async {
        emit(
          state.copyWith(
            isMutating: false,
            errorMessage: failure.message,
          ),
        );
      },
      (_) async {
        final refreshed = await _getDailyIntake();
        refreshed.fold(
          (failure) => emit(
            state.copyWith(
              isMutating: false,
              errorMessage: failure.message,
            ),
          ),
          (summary) => emit(
            state.copyWith(
              summary: summary,
              isMutating: false,
              feedbackMessage: '+${event.amountMl} ml registrados',
            ),
          ),
        );
      },
    );
  }

  Future<void> _onMealDeleted(
    DailyIntakeMealDeleted event,
    Emitter<DailyIntakeState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true, clearFeedback: true));
    final result = await _deleteMeal(event.mealId);
    await result.fold(
      (failure) async {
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
      },
      (_) async {
        final refreshed = await _getDailyIntake();
        refreshed.fold(
          (failure) {
            emit(
              state.copyWith(
                isMutating: false,
                errorMessage: failure.message,
              ),
            );
            if (event.resultCompleter != null &&
                !event.resultCompleter!.isCompleted) {
              event.resultCompleter!.complete(true);
            }
          },
          (summary) {
            emit(
              state.copyWith(
                summary: summary,
                isMutating: false,
                feedbackMessage: 'Comida eliminada',
              ),
            );
            if (event.resultCompleter != null &&
                !event.resultCompleter!.isCompleted) {
              event.resultCompleter!.complete(true);
            }
          },
        );
      },
    );
  }
}
