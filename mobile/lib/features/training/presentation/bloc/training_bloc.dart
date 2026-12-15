import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/training_entities.dart';
import '../../domain/usecases/training_usecases.dart';

sealed class TrainingEvent extends Equatable {
  const TrainingEvent();

  @override
  List<Object?> get props => [];
}

final class TrainingLoadRequested extends TrainingEvent {
  const TrainingLoadRequested({this.silent = false, this.completer});

  final bool silent;
  final Completer<void>? completer;

  @override
  List<Object?> get props => [silent];
}

final class TrainingExercisesSearched extends TrainingEvent {
  const TrainingExercisesSearched({this.muscleGroup, this.query = ''});

  final MuscleGroup? muscleGroup;
  final String query;

  @override
  List<Object?> get props => [muscleGroup, query];
}

final class TrainingCustomExerciseCreated extends TrainingEvent {
  const TrainingCustomExerciseCreated({
    required this.name,
    required this.muscleGroup,
    this.instructions,
    this.visualCue,
    this.resultCompleter,
  });

  final String name;
  final MuscleGroup muscleGroup;
  final String? instructions;
  final String? visualCue;
  final Completer<ExerciseItem?>? resultCompleter;

  @override
  List<Object?> get props => [name, muscleGroup, instructions, visualCue];
}

final class TrainingRoutineDaySaved extends TrainingEvent {
  const TrainingRoutineDaySaved({
    required this.weekday,
    required this.title,
    required this.includeDailySpinning,
    required this.exercises,
    this.resultCompleter,
  });

  final int weekday;
  final String title;
  final bool includeDailySpinning;
  final List<RoutineExerciseSlotInput> exercises;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [weekday, title, includeDailySpinning, exercises];
}

final class TrainingWorkoutStarted extends TrainingEvent {
  const TrainingWorkoutStarted({this.routineId, required this.title});

  final String? routineId;
  final String title;

  @override
  List<Object?> get props => [routineId, title];
}

final class TrainingExerciseHistoryRequested extends TrainingEvent {
  const TrainingExerciseHistoryRequested(this.exerciseId);

  final String exerciseId;

  @override
  List<Object?> get props => [exerciseId];
}

final class TrainingSetLogged extends TrainingEvent {
  const TrainingSetLogged({
    required this.exerciseId,
    required this.setNumber,
    required this.reps,
    required this.weightValue,
    required this.weightUnit,
    this.rpe,
    this.restSeconds,
    this.resultCompleter,
  });

  final String exerciseId;
  final int setNumber;
  final int reps;
  final double weightValue;
  final WeightUnit weightUnit;
  final double? rpe;
  final int? restSeconds;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [
        exerciseId,
        setNumber,
        reps,
        weightValue,
        weightUnit,
        rpe,
        restSeconds,
      ];
}

final class TrainingWorkoutFinished extends TrainingEvent {
  const TrainingWorkoutFinished({this.notes, this.resultCompleter});

  final String? notes;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [notes];
}

final class TrainingSpinningLogged extends TrainingEvent {
  const TrainingSpinningLogged({
    required this.durationMinutes,
    required this.resistanceLevel,
    this.avgHeartRate,
    this.notes,
    this.resultCompleter,
  });

  final int durationMinutes;
  final int resistanceLevel;
  final int? avgHeartRate;
  final String? notes;
  final Completer<bool>? resultCompleter;

  @override
  List<Object?> get props => [durationMinutes, resistanceLevel, avgHeartRate, notes];
}

class TrainingState extends Equatable {
  const TrainingState({
    this.isLoading = false,
    this.isMutating = false,
    this.routines = const [],
    this.exercises = const [],
    this.activeSession,
    this.exerciseHistory = const {},
    this.spinningSummary = const DailySpinningSummary.empty(),
    this.errorMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final List<WeeklyRoutineDay> routines;
  final List<ExerciseItem> exercises;
  final WorkoutSession? activeSession;
  final Map<String, List<WorkoutSetLog>> exerciseHistory;
  final DailySpinningSummary spinningSummary;
  final String? errorMessage;

  WeeklyRoutineDay? routineForWeekday(int weekday) {
    for (final r in routines) {
      if (r.weekday == weekday) return r;
    }
    return null;
  }

  TrainingState copyWith({
    bool? isLoading,
    bool? isMutating,
    List<WeeklyRoutineDay>? routines,
    List<ExerciseItem>? exercises,
    WorkoutSession? activeSession,
    bool clearActiveSession = false,
    Map<String, List<WorkoutSetLog>>? exerciseHistory,
    DailySpinningSummary? spinningSummary,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TrainingState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      routines: routines ?? this.routines,
      exercises: exercises ?? this.exercises,
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
      exerciseHistory: exerciseHistory ?? this.exerciseHistory,
      spinningSummary: spinningSummary ?? this.spinningSummary,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isMutating,
        routines,
        exercises,
        activeSession,
        exerciseHistory,
        spinningSummary,
        errorMessage,
      ];
}

class TrainingBloc extends Bloc<TrainingEvent, TrainingState> {
  TrainingBloc({
    required SearchExercisesUseCase searchExercises,
    required CreateExerciseUseCase createExercise,
    required ListWeeklyRoutinesUseCase listWeeklyRoutines,
    required UpsertRoutineDayUseCase upsertRoutineDay,
    required StartWorkoutSessionUseCase startWorkoutSession,
    required LogWorkoutSetUseCase logWorkoutSet,
    required FinishWorkoutSessionUseCase finishWorkoutSession,
    required GetExerciseHistoryUseCase getExerciseHistory,
    required LogSpinningUseCase logSpinning,
    required GetDailySpinningUseCase getDailySpinning,
  })  : _searchExercises = searchExercises,
        _createExercise = createExercise,
        _listWeeklyRoutines = listWeeklyRoutines,
        _upsertRoutineDay = upsertRoutineDay,
        _startWorkoutSession = startWorkoutSession,
        _logWorkoutSet = logWorkoutSet,
        _finishWorkoutSession = finishWorkoutSession,
        _getExerciseHistory = getExerciseHistory,
        _logSpinning = logSpinning,
        _getDailySpinning = getDailySpinning,
        super(const TrainingState()) {
    on<TrainingLoadRequested>(_onLoad);
    on<TrainingExercisesSearched>(_onSearchExercises);
    on<TrainingCustomExerciseCreated>(_onCreateExercise);
    on<TrainingRoutineDaySaved>(_onSaveRoutineDay);
    on<TrainingWorkoutStarted>(_onStartWorkout);
    on<TrainingExerciseHistoryRequested>(_onLoadHistory);
    on<TrainingSetLogged>(_onLogSet);
    on<TrainingWorkoutFinished>(_onFinishWorkout);
    on<TrainingSpinningLogged>(_onLogSpinning);
  }

  final SearchExercisesUseCase _searchExercises;
  final CreateExerciseUseCase _createExercise;
  final ListWeeklyRoutinesUseCase _listWeeklyRoutines;
  final UpsertRoutineDayUseCase _upsertRoutineDay;
  final StartWorkoutSessionUseCase _startWorkoutSession;
  final LogWorkoutSetUseCase _logWorkoutSet;
  final FinishWorkoutSessionUseCase _finishWorkoutSession;
  final GetExerciseHistoryUseCase _getExerciseHistory;
  final LogSpinningUseCase _logSpinning;
  final GetDailySpinningUseCase _getDailySpinning;

  Future<void> _onLoad(
    TrainingLoadRequested event,
    Emitter<TrainingState> emit,
  ) async {
    if (!event.silent) {
      emit(state.copyWith(isLoading: true, clearError: true));
    }
    try {
      final results = await Future.wait<dynamic>([
        _listWeeklyRoutines(),
        _searchExercises(limit: 100),
        _getDailySpinning(),
      ]);
      emit(
        state.copyWith(
          isLoading: false,
          routines: results[0] as List<WeeklyRoutineDay>,
          exercises: results[1] as List<ExerciseItem>,
          spinningSummary: results[2] as DailySpinningSummary,
          clearError: true,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'No se pudo cargar tu módulo de entrenamiento.',
        ),
      );
    } finally {
      if (event.completer != null && !event.completer!.isCompleted) {
        event.completer!.complete();
      }
    }
  }

  Future<void> _onSearchExercises(
    TrainingExercisesSearched event,
    Emitter<TrainingState> emit,
  ) async {
    try {
      final items = await _searchExercises(
        muscleGroup: event.muscleGroup,
        query: event.query,
        limit: 100,
      );
      emit(state.copyWith(exercises: items, clearError: true));
    } catch (_) {
      emit(
        state.copyWith(
          errorMessage: 'No se pudo filtrar el catálogo de ejercicios.',
        ),
      );
    }
  }

  Future<void> _onCreateExercise(
    TrainingCustomExerciseCreated event,
    Emitter<TrainingState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      final created = await _createExercise(
        name: event.name,
        muscleGroup: event.muscleGroup,
        instructions: event.instructions,
        visualCue: event.visualCue,
      );
      emit(
        state.copyWith(
          isMutating: false,
          exercises: [created, ...state.exercises],
        ),
      );
      event.resultCompleter?.complete(created);
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo crear el ejercicio personalizado.',
        ),
      );
      event.resultCompleter?.complete(null);
    }
  }

  Future<void> _onSaveRoutineDay(
    TrainingRoutineDaySaved event,
    Emitter<TrainingState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      final saved = await _upsertRoutineDay(
        weekday: event.weekday,
        title: event.title,
        includeDailySpinning: event.includeDailySpinning,
        exercises: event.exercises,
      );
      final updated = [
        for (final r in state.routines)
          if (r.weekday != event.weekday) r,
        saved,
      ]..sort((a, b) => a.weekday.compareTo(b.weekday));
      emit(state.copyWith(isMutating: false, routines: updated));
      event.resultCompleter?.complete(true);
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo guardar la rutina del día.',
        ),
      );
      event.resultCompleter?.complete(false);
    }
  }

  Future<void> _onStartWorkout(
    TrainingWorkoutStarted event,
    Emitter<TrainingState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      final session = await _startWorkoutSession(
        routineId: event.routineId,
        title: event.title,
      );
      emit(state.copyWith(isMutating: false, activeSession: session));
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo iniciar la sesión de entrenamiento.',
        ),
      );
    }
  }

  Future<void> _onLoadHistory(
    TrainingExerciseHistoryRequested event,
    Emitter<TrainingState> emit,
  ) async {
    try {
      final sets = await _getExerciseHistory(exerciseId: event.exerciseId);
      final next = Map<String, List<WorkoutSetLog>>.from(state.exerciseHistory)
        ..[event.exerciseId] = sets;
      emit(state.copyWith(exerciseHistory: next));
    } catch (_) {
      // Keep UI responsive if history lookup fails.
    }
  }

  Future<void> _onLogSet(
    TrainingSetLogged event,
    Emitter<TrainingState> emit,
  ) async {
    final active = state.activeSession;
    if (active == null) {
      event.resultCompleter?.complete(false);
      return;
    }
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      final logged = await _logWorkoutSet(
        sessionId: active.id,
        exerciseId: event.exerciseId,
        setNumber: event.setNumber,
        reps: event.reps,
        weightValue: event.weightValue,
        weightUnit: event.weightUnit,
        rpe: event.rpe,
        restSeconds: event.restSeconds,
      );
      final updatedSession = WorkoutSession(
        id: active.id,
        userId: active.userId,
        routineId: active.routineId,
        title: active.title,
        startedAt: active.startedAt,
        finishedAt: active.finishedAt,
        notes: active.notes,
        sets: [...active.sets, logged],
      );
      final nextHistory =
          Map<String, List<WorkoutSetLog>>.from(state.exerciseHistory);
      nextHistory[event.exerciseId] = [
        logged,
        ...(nextHistory[event.exerciseId] ?? const []),
      ];
      emit(
        state.copyWith(
          isMutating: false,
          activeSession: updatedSession,
          exerciseHistory: nextHistory,
        ),
      );
      event.resultCompleter?.complete(true);
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo registrar la serie.',
        ),
      );
      event.resultCompleter?.complete(false);
    }
  }

  Future<void> _onFinishWorkout(
    TrainingWorkoutFinished event,
    Emitter<TrainingState> emit,
  ) async {
    final active = state.activeSession;
    if (active == null) {
      event.resultCompleter?.complete(false);
      return;
    }
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      await _finishWorkoutSession(sessionId: active.id, notes: event.notes);
      emit(state.copyWith(isMutating: false, clearActiveSession: true));
      event.resultCompleter?.complete(true);
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo finalizar la sesión.',
        ),
      );
      event.resultCompleter?.complete(false);
    }
  }

  Future<void> _onLogSpinning(
    TrainingSpinningLogged event,
    Emitter<TrainingState> emit,
  ) async {
    emit(state.copyWith(isMutating: true, clearError: true));
    try {
      await _logSpinning(
        durationMinutes: event.durationMinutes,
        resistanceLevel: event.resistanceLevel,
        avgHeartRate: event.avgHeartRate,
        notes: event.notes,
      );
      final summary = await _getDailySpinning();
      emit(state.copyWith(isMutating: false, spinningSummary: summary));
      event.resultCompleter?.complete(true);
    } catch (_) {
      emit(
        state.copyWith(
          isMutating: false,
          errorMessage: 'No se pudo registrar la sesión de spinning.',
        ),
      );
      event.resultCompleter?.complete(false);
    }
  }
}
