import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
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
  const DailyIntakeLoadRequested({
    this.silent = false,
    this.date,
    this.forceRefresh = false,
  });

  final bool silent;
  final String? date;
  final bool forceRefresh;

  @override
  List<Object?> get props => [silent, date, forceRefresh];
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

final class DailyIntakeCacheInvalidated extends DailyIntakeEvent {
  const DailyIntakeCacheInvalidated({this.date});

  /// Target `YYYY-MM-DD` key to evict, or `null` to clear all entries.
  final String? date;

  @override
  List<Object?> get props => [date];
}

final class DailyIntakeCacheCleared extends DailyIntakeEvent {
  const DailyIntakeCacheCleared();
}

// --- State ---

class DailyIntakeState extends Equatable {
  const DailyIntakeState({
    this.summary = const DailyIntakeSummary.empty(),
    this.selectedDate,
    this.isLoading = false,
    this.isSwitchingDay = false,
    this.isMutating = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final DailyIntakeSummary summary;
  final String? selectedDate;
  final bool isLoading;
  final bool isSwitchingDay;
  final bool isMutating;
  final String? errorMessage;
  final String? feedbackMessage;

  DailyIntakeState copyWith({
    DailyIntakeSummary? summary,
    String? selectedDate,
    bool? isLoading,
    bool? isSwitchingDay,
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
      isSwitchingDay: isSwitchingDay ?? this.isSwitchingDay,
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
        isSwitchingDay,
        isMutating,
        errorMessage,
        feedbackMessage,
      ];
}

/// Manages daily nutrition and hydration summary state on the dashboard
/// with an in-memory per-date `stale-while-revalidate` cache.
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
    on<DailyIntakeCacheInvalidated>(_onCacheInvalidated);
    on<DailyIntakeCacheCleared>(_onCacheCleared);
  }

  static const int maxCacheEntries = 60;

  final GetDailyIntakeUseCase _getDailyIntake;
  final LogWaterUseCase _logWater;
  final DeleteMealUseCase _deleteMeal;

  final Map<String, DailyIntakeSummary> _dailyCache =
      <String, DailyIntakeSummary>{};
  int _loadGeneration = 0;
  String? _activeDateKey;

  @visibleForTesting
  int get cacheLength => _dailyCache.length;

  @visibleForTesting
  bool hasCachedDate(String date) => _dailyCache.containsKey(date);

  static String _todayKey() {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '${now.year}-$m-$d';
  }

  String _resolveKey(String? rawDate) {
    final trimmed = rawDate?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      return trimmed;
    }
    return _todayKey();
  }

  void _putCache(String key, DailyIntakeSummary summary) {
    if (_dailyCache.containsKey(key)) {
      _dailyCache.remove(key);
    } else if (_dailyCache.length >= maxCacheEntries) {
      _dailyCache.remove(_dailyCache.keys.first);
    }
    _dailyCache[key] = summary;
  }

  Future<void> _onLoadRequested(
    DailyIntakeLoadRequested event,
    Emitter<DailyIntakeState> emit,
  ) async {
    final rawTarget = event.date ?? state.selectedDate;
    final targetKey = _resolveKey(rawTarget);
    final gen = ++_loadGeneration;
    _activeDateKey = targetKey;

    final cached = !event.forceRefresh ? _dailyCache[targetKey] : null;
    if (cached != null) {
      emit(
        state.copyWith(
          summary: cached,
          selectedDate: targetKey,
          isLoading: false,
          isSwitchingDay: false,
          clearError: true,
          clearFeedback: true,
        ),
      );

      // Stale-while-revalidate: refresh silently in the background.
      final bgResult = await _getDailyIntake(date: rawTarget);
      if (isClosed || gen != _loadGeneration || _activeDateKey != targetKey) {
        return;
      }
      bgResult.fold(
        (_) {
          // Keep cached data if background revalidation fails.
        },
        (fresh) {
          final storeKey = fresh.date.isNotEmpty ? fresh.date : targetKey;
          _putCache(storeKey, fresh);
          if (_activeDateKey == targetKey) {
            emit(
              state.copyWith(
                summary: fresh,
                selectedDate: targetKey,
                isLoading: false,
                isSwitchingDay: false,
                clearError: true,
              ),
            );
          }
        },
      );
      return;
    }

    final switchingDay =
        !event.forceRefresh && !event.silent && event.date != null;
    if (!event.silent) {
      emit(
        state.copyWith(
          selectedDate: targetKey,
          isLoading: true,
          isSwitchingDay: switchingDay,
          clearError: true,
          clearFeedback: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          selectedDate: targetKey,
          clearError: true,
          clearFeedback: true,
        ),
      );
    }

    final result = await _getDailyIntake(date: rawTarget);
    if (isClosed || gen != _loadGeneration || _activeDateKey != targetKey) {
      return;
    }
    result.fold(
      (failure) => emit(
        state.copyWith(
          isLoading: false,
          isSwitchingDay: false,
          errorMessage: failure.message,
        ),
      ),
      (summary) {
        final storeKey = summary.date.isNotEmpty ? summary.date : targetKey;
        _putCache(storeKey, summary);
        emit(
          state.copyWith(
            summary: summary,
            selectedDate: targetKey,
            isLoading: false,
            isSwitchingDay: false,
            clearError: true,
          ),
        );
      },
    );
  }

  Future<void> _onHydrationAdded(
    DailyIntakeHydrationAdded event,
    Emitter<DailyIntakeState> emit,
  ) async {
    final targetKey = _resolveKey(state.selectedDate);
    _dailyCache.remove(targetKey);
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
        final refreshed = await _getDailyIntake(date: state.selectedDate);
        refreshed.fold(
          (failure) => emit(
            state.copyWith(
              isMutating: false,
              errorMessage: failure.message,
            ),
          ),
          (summary) {
            final storeKey = summary.date.isNotEmpty ? summary.date : targetKey;
            _putCache(storeKey, summary);
            emit(
              state.copyWith(
                summary: summary,
                isMutating: false,
                feedbackMessage: '+${event.amountMl} ml registrados',
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _onMealDeleted(
    DailyIntakeMealDeleted event,
    Emitter<DailyIntakeState> emit,
  ) async {
    final targetKey = _resolveKey(state.selectedDate);
    _dailyCache.remove(targetKey);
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
        final refreshed = await _getDailyIntake(date: state.selectedDate);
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
            final storeKey = summary.date.isNotEmpty ? summary.date : targetKey;
            _putCache(storeKey, summary);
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

  void _onCacheInvalidated(
    DailyIntakeCacheInvalidated event,
    Emitter<DailyIntakeState> emit,
  ) {
    final key = event.date?.trim();
    if (key == null || key.isEmpty) {
      _dailyCache.clear();
    } else {
      _dailyCache.remove(key);
    }
  }

  void _onCacheCleared(
    DailyIntakeCacheCleared event,
    Emitter<DailyIntakeState> emit,
  ) {
    _dailyCache.clear();
  }
}
