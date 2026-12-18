import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/analytics_entities.dart';
import '../../domain/services/progress_photo_local_store.dart';
import '../../domain/usecases/get_progress_analytics_usecase.dart';
import '../../domain/usecases/get_weekly_adherence_usecase.dart';
import '../../domain/usecases/sprint10_analytics_usecases.dart';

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

final class ProgressAnalyticsPhotoAdded extends ProgressAnalyticsEvent {
  const ProgressAnalyticsPhotoAdded({
    required this.fileName,
    required this.category,
    this.weightKgSnapshot,
  });

  final String fileName;
  final ProgressPhotoCategory category;
  final double? weightKgSnapshot;

  @override
  List<Object?> get props => [fileName, category, weightKgSnapshot];
}

final class ProgressAnalyticsPhotoDeleted extends ProgressAnalyticsEvent {
  const ProgressAnalyticsPhotoDeleted(this.photoId, {this.fileName});

  final String photoId;
  final String? fileName;

  @override
  List<Object?> get props => [photoId, fileName];
}

// --- State ---

class ProgressAnalyticsState extends Equatable {
  const ProgressAnalyticsState({
    this.selectedRange = AnalyticsRange.d30,
    this.analytics = const ProgressAnalytics.empty(),
    this.weeklyAdherence,
    this.calendar,
    this.milestones,
    this.progressPhotos = const [],
    this.isLoading = false,
    this.isRefreshing = false,
    this.errorMessage,
  });

  final AnalyticsRange selectedRange;
  final ProgressAnalytics analytics;
  final WeeklyAdherenceReport? weeklyAdherence;
  final CalendarRangeSummary? calendar;
  final MilestonesReport? milestones;
  final List<ProgressPhoto> progressPhotos;
  final bool isLoading;
  final bool isRefreshing;
  final String? errorMessage;

  ProgressAnalyticsState copyWith({
    AnalyticsRange? selectedRange,
    ProgressAnalytics? analytics,
    WeeklyAdherenceReport? weeklyAdherence,
    CalendarRangeSummary? calendar,
    MilestonesReport? milestones,
    List<ProgressPhoto>? progressPhotos,
    bool? isLoading,
    bool? isRefreshing,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ProgressAnalyticsState(
      selectedRange: selectedRange ?? this.selectedRange,
      analytics: analytics ?? this.analytics,
      weeklyAdherence: weeklyAdherence ?? this.weeklyAdherence,
      calendar: calendar ?? this.calendar,
      milestones: milestones ?? this.milestones,
      progressPhotos: progressPhotos ?? this.progressPhotos,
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
        calendar,
        milestones,
        progressPhotos,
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
    GetCalendarUseCase? getCalendar,
    GetMilestonesUseCase? getMilestones,
    ListProgressPhotosUseCase? listProgressPhotos,
    CreateProgressPhotoUseCase? createProgressPhoto,
    DeleteProgressPhotoUseCase? deleteProgressPhoto,
    ProgressPhotoLocalStore? localPhotoStore,
  })  : _getProgressAnalytics = getProgressAnalytics,
        _getWeeklyAdherence = getWeeklyAdherence,
        _getCalendar = getCalendar,
        _getMilestones = getMilestones,
        _listProgressPhotos = listProgressPhotos,
        _createProgressPhoto = createProgressPhoto,
        _deleteProgressPhoto = deleteProgressPhoto,
        _localPhotoStore = localPhotoStore,
        super(const ProgressAnalyticsState(isLoading: true)) {
    on<ProgressAnalyticsLoadRequested>(_onLoadRequested);
    on<ProgressAnalyticsPhotoAdded>(_onPhotoAdded);
    on<ProgressAnalyticsPhotoDeleted>(_onPhotoDeleted);
  }

  final GetProgressAnalyticsUseCase _getProgressAnalytics;
  final GetWeeklyAdherenceUseCase? _getWeeklyAdherence;
  final GetCalendarUseCase? _getCalendar;
  final GetMilestonesUseCase? _getMilestones;
  final ListProgressPhotosUseCase? _listProgressPhotos;
  final CreateProgressPhotoUseCase? _createProgressPhoto;
  final DeleteProgressPhotoUseCase? _deleteProgressPhoto;
  final ProgressPhotoLocalStore? _localPhotoStore;

  String _formatDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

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

      final now = DateTime.now();
      final weekStart = now.subtract(const Duration(days: 13));

      final progressFuture = _getProgressAnalytics(range: targetRange);
      final adherenceFuture = _getWeeklyAdherence?.call();
      final calendarFuture = _getCalendar?.call(
        start: _formatDate(weekStart),
        end: _formatDate(now),
      );
      final milestonesFuture = _getMilestones?.call();
      final photosFuture = _listProgressPhotos?.call();

      final result = await progressFuture;
      final adherenceResult =
          adherenceFuture != null ? await adherenceFuture : null;
      final calendarResult =
          calendarFuture != null ? await calendarFuture : null;
      final milestonesResult =
          milestonesFuture != null ? await milestonesFuture : null;
      final photosResult = photosFuture != null ? await photosFuture : null;

      final adherence = adherenceResult?.fold<WeeklyAdherenceReport?>(
        (_) => state.weeklyAdherence,
        (report) => report,
      );
      final calendar = calendarResult?.fold<CalendarRangeSummary?>(
        (_) => state.calendar,
        (c) => c,
      );
      final milestones = milestonesResult?.fold<MilestonesReport?>(
        (_) => state.milestones,
        (m) => m,
      );
      final photos = photosResult?.fold<List<ProgressPhoto>>(
        (_) => state.progressPhotos,
        (p) => p,
      );

      result.fold(
        (failure) => emit(
          state.copyWith(
            weeklyAdherence: adherence,
            calendar: calendar,
            milestones: milestones,
            progressPhotos: photos,
            isLoading: false,
            isRefreshing: false,
            errorMessage: failure.message,
          ),
        ),
        (analytics) => emit(
          state.copyWith(
            analytics: analytics,
            weeklyAdherence: adherence,
            calendar: calendar,
            milestones: milestones,
            progressPhotos: photos,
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

  Future<void> _onPhotoAdded(
    ProgressAnalyticsPhotoAdded event,
    Emitter<ProgressAnalyticsState> emit,
  ) async {
    final creator = _createProgressPhoto;
    if (creator == null) return;
    final res = await creator(
      fileName: event.fileName,
      category: event.category,
      weightKgSnapshot: event.weightKgSnapshot,
    );
    res.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (created) => emit(
        state.copyWith(
          progressPhotos: [created, ...state.progressPhotos],
          clearError: true,
        ),
      ),
    );
  }

  Future<void> _onPhotoDeleted(
    ProgressAnalyticsPhotoDeleted event,
    Emitter<ProgressAnalyticsState> emit,
  ) async {
    final deleter = _deleteProgressPhoto;
    if (deleter == null) return;
    final res = await deleter(event.photoId);
    await res.fold(
      (failure) async => emit(state.copyWith(errorMessage: failure.message)),
      (_) async {
        final targetPhoto = state.progressPhotos
            .where((p) => p.id == event.photoId)
            .firstOrNull;
        final fileName = event.fileName ?? targetPhoto?.fileName;
        if (fileName != null) {
          await _localPhotoStore?.deleteLocalFile(fileName);
        }
        emit(
          state.copyWith(
            progressPhotos: state.progressPhotos
                .where((p) => p.id != event.photoId)
                .toList(growable: false),
            clearError: true,
          ),
        );
      },
    );
  }
}
