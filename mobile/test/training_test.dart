import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/features/training/domain/entities/training_entities.dart';
import 'package:fitcore_mobile/features/training/domain/repositories/training_repository.dart';
import 'package:fitcore_mobile/features/training/domain/usecases/training_usecases.dart';
import 'package:fitcore_mobile/features/training/presentation/bloc/training_bloc.dart';
import 'package:fitcore_mobile/features/training/presentation/pages/training_page.dart';
import 'package:fitcore_mobile/features/training/presentation/widgets/rest_countdown_banner.dart';

class _FakeTimezoneProvider implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'UTC';
}

class _FakeTrainingRepository implements TrainingRepository {
  final List<ExerciseItem> _exercises = [
    const ExerciseItem(
      id: 'ex-1',
      name: 'Press de banca plano',
      muscleGroup: MuscleGroup.chest,
      visualCue: 'Retracción escapular',
    ),
    const ExerciseItem(
      id: 'ex-2',
      name: 'Sentadilla con barra',
      muscleGroup: MuscleGroup.quads,
    ),
  ];

  final List<WeeklyRoutineDay> _routines = [];
  final List<WorkoutSetLog> _sets = [];
  final List<SpinningSession> _spinning = [];

  @override
  Future<List<ExerciseItem>> searchExercises({
    MuscleGroup? muscleGroup,
    String query = '',
    int limit = 50,
  }) async {
    return _exercises.where((e) {
      if (muscleGroup != null && e.muscleGroup != muscleGroup) return false;
      if (query.isNotEmpty &&
          !e.name.toLowerCase().contains(query.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<ExerciseItem> createExercise({
    required String name,
    required MuscleGroup muscleGroup,
    String? instructions,
    String? visualCue,
  }) async {
    final created = ExerciseItem(
      id: 'ex-custom-${_exercises.length + 1}',
      userId: 'user-1',
      name: name,
      muscleGroup: muscleGroup,
      instructions: instructions,
      visualCue: visualCue,
    );
    _exercises.add(created);
    return created;
  }

  @override
  Future<List<WeeklyRoutineDay>> listWeeklyRoutines() async =>
      List<WeeklyRoutineDay>.from(_routines);

  @override
  Future<WeeklyRoutineDay> upsertRoutineDay({
    required int weekday,
    required String title,
    required bool includeDailySpinning,
    required List<RoutineExerciseSlotInput> exercises,
  }) async {
    final day = WeeklyRoutineDay(
      id: 'routine-$weekday',
      userId: 'user-1',
      weekday: weekday,
      title: title,
      includeDailySpinning: includeDailySpinning,
      updatedAt: DateTime.now().toUtc(),
      exercises: [
        for (final s in exercises)
          RoutineExerciseSlot(
            id: 'slot-${s.sortOrder}',
            exerciseId: s.exerciseId,
            exercise: _exercises.firstWhere((e) => e.id == s.exerciseId),
            sortOrder: s.sortOrder,
            targetSets: s.targetSets,
            targetReps: s.targetReps,
            restSeconds: s.restSeconds,
          ),
      ],
    );
    _routines.removeWhere((r) => r.weekday == weekday);
    _routines.add(day);
    return day;
  }

  @override
  Future<WorkoutSession> startWorkoutSession({
    String? routineId,
    required String title,
    String? notes,
  }) async {
    return WorkoutSession(
      id: 'sess-1',
      userId: 'user-1',
      routineId: routineId,
      title: title,
      startedAt: DateTime.now().toUtc(),
      notes: notes,
      sets: const [],
    );
  }

  @override
  Future<WorkoutSetLog> logWorkoutSet({
    required String sessionId,
    required String exerciseId,
    required int setNumber,
    required int reps,
    required double weightValue,
    required WeightUnit weightUnit,
    double? rpe,
    int? restSeconds,
  }) async {
    final logged = WorkoutSetLog(
      id: 'set-${_sets.length + 1}',
      sessionId: sessionId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      reps: reps,
      weightValue: weightValue,
      weightUnit: weightUnit,
      rpe: rpe,
      restSeconds: restSeconds,
      loggedAt: DateTime.now().toUtc(),
    );
    _sets.add(logged);
    return logged;
  }

  @override
  Future<WorkoutSession> finishWorkoutSession({
    required String sessionId,
    String? notes,
  }) async {
    return WorkoutSession(
      id: sessionId,
      userId: 'user-1',
      title: 'Finished',
      startedAt: DateTime.now().toUtc(),
      finishedAt: DateTime.now().toUtc(),
      notes: notes,
      sets: List<WorkoutSetLog>.from(_sets),
    );
  }

  @override
  Future<List<WorkoutSetLog>> getExerciseHistory({
    required String exerciseId,
    int limit = 10,
  }) async {
    return _sets
        .where((s) => s.exerciseId == exerciseId)
        .take(limit)
        .toList();
  }

  @override
  Future<SpinningSession> logSpinning({
    required int durationMinutes,
    required int resistanceLevel,
    int? avgHeartRate,
    String? notes,
  }) async {
    final cal = estimateSpinningCaloriesPreview(
      weightKg: 75,
      durationMinutes: durationMinutes,
      resistanceLevel: resistanceLevel,
      avgHeartRate: avgHeartRate,
    );
    final s = SpinningSession(
      id: 'spin-${_spinning.length + 1}',
      userId: 'user-1',
      durationMinutes: durationMinutes,
      resistanceLevel: resistanceLevel,
      avgHeartRate: avgHeartRate,
      caloriesBurned: cal,
      notes: notes,
      performedAt: DateTime.now().toUtc(),
    );
    _spinning.add(s);
    return s;
  }

  @override
  Future<DailySpinningSummary> getDailySpinning({
    required String date,
    required String timezone,
  }) async {
    final totalCal =
        _spinning.fold<double>(0, (sum, s) => sum + s.caloriesBurned);
    final totalMin =
        _spinning.fold<int>(0, (sum, s) => sum + s.durationMinutes);
    return DailySpinningSummary(
      date: date,
      totalCaloriesBurned: totalCal,
      totalDurationMinutes: totalMin,
      sessions: List<SpinningSession>.from(_spinning),
    );
  }
}

TrainingBloc _buildBloc(_FakeTrainingRepository repo) {
  final tz = _FakeTimezoneProvider();
  return TrainingBloc(
    searchExercises: SearchExercisesUseCase(repo),
    createExercise: CreateExerciseUseCase(repo),
    listWeeklyRoutines: ListWeeklyRoutinesUseCase(repo),
    upsertRoutineDay: UpsertRoutineDayUseCase(repo),
    startWorkoutSession: StartWorkoutSessionUseCase(repo),
    logWorkoutSet: LogWorkoutSetUseCase(repo),
    finishWorkoutSession: FinishWorkoutSessionUseCase(repo),
    getExerciseHistory: GetExerciseHistoryUseCase(repo),
    logSpinning: LogSpinningUseCase(repo),
    getDailySpinning: GetDailySpinningUseCase(repo, tz),
  );
}

void main() {
  test('convertWeight converts accurately between kg and lb', () {
    expect(
      convertWeight(100, WeightUnit.kg, WeightUnit.lb),
      closeTo(220.46, 0.01),
    );
    expect(
      convertWeight(220.46, WeightUnit.lb, WeightUnit.kg),
      closeTo(100.0, 0.02),
    );
    expect(convertWeight(50, WeightUnit.kg, WeightUnit.kg), 50.0);
  });

  test('TrainingBloc loads, saves routine, logs workout, and logs spinning',
      () async {
    final repo = _FakeTrainingRepository();
    final bloc = _buildBloc(repo);
    addTearDown(bloc.close);

    bloc.add(const TrainingLoadRequested());
    await expectLater(
      bloc.stream,
      emitsThrough(
        isA<TrainingState>().having((s) => s.exercises.length, 'exercises', 2),
      ),
    );

    final routineDone = Completer<bool>();
    bloc.add(
      TrainingRoutineDaySaved(
        weekday: 1,
        title: 'Empuje',
        includeDailySpinning: true,
        exercises: const [
          RoutineExerciseSlotInput(
            exerciseId: 'ex-1',
            sortOrder: 0,
            targetSets: 4,
            targetReps: '8-10',
            restSeconds: 90,
          ),
        ],
        resultCompleter: routineDone,
      ),
    );
    expect(await routineDone.future, isTrue);

    bloc.add(const TrainingWorkoutStarted(title: 'Empuje'));
    await expectLater(
      bloc.stream,
      emitsThrough(
        isA<TrainingState>().having((s) => s.activeSession, 'active', isNotNull),
      ),
    );

    final setDone = Completer<bool>();
    bloc.add(
      TrainingSetLogged(
        exerciseId: 'ex-1',
        setNumber: 1,
        reps: 10,
        weightValue: 60,
        weightUnit: WeightUnit.kg,
        resultCompleter: setDone,
      ),
    );
    expect(await setDone.future, isTrue);

    final spinDone = Completer<bool>();
    bloc.add(
      TrainingSpinningLogged(
        durationMinutes: 30,
        resistanceLevel: 6,
        avgHeartRate: 148,
        resultCompleter: spinDone,
      ),
    );
    expect(await spinDone.future, isTrue);
    expect(bloc.state.spinningSummary.totalDurationMinutes, 30);
    expect(bloc.state.spinningSummary.totalCaloriesBurned, greaterThan(0));
  });

  testWidgets('RestCountdownBanner ticks and disposes Timer cleanly',
      (tester) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: RestCountdownBanner(
            initialSeconds: 5,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );

    expect(find.text('00:05'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:03'), findsOneWidget);

    await tester.tap(find.text('+30 s'));
    await tester.pump();
    expect(find.text('00:33'), findsOneWidget);

    // Unmount widget and verify no pending timers remain.
    await tester.pumpWidget(const SizedBox.shrink());
    expect(dismissed, isFalse);
  });

  testWidgets(
      'TrainingPage renders all 3 sections on compact 375x667 viewport with reduced motion',
      (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final repo = _FakeTrainingRepository();
    final bloc = _buildBloc(repo)..add(const TrainingLoadRequested());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 667),
          disableAnimations: true,
        ),
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: BlocProvider<TrainingBloc>.value(
            value: bloc,
            child: const Scaffold(
              body: TrainingPage(userWeightKg: 75),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agregar ejercicio'), findsOneWidget);

    await tester.tap(find.text('En vivo'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión libre'), findsOneWidget);

    await tester.tap(find.text('Spinning'));
    await tester.pumpAndSettle();
    expect(find.text('Tracker de spinning'), findsOneWidget);
    expect(find.text('Registrar spinning'), findsOneWidget);
  });

  testWidgets(
      'TrainingPage hydrates pre-existing routine for today after async load without switching weekdays',
      (tester) async {
    final repo = _FakeTrainingRepository();
    final today = DateTime.now().weekday;
    await repo.upsertRoutineDay(
      weekday: today,
      title: 'Fuerza Superior Hoy',
      includeDailySpinning: true,
      exercises: const [
        RoutineExerciseSlotInput(
          exerciseId: 'ex-1',
          sortOrder: 0,
          targetSets: 4,
          targetReps: '6-8',
          restSeconds: 120,
        ),
      ],
    );

    final bloc = _buildBloc(repo);
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: BlocProvider<TrainingBloc>.value(
          value: bloc,
          child: const Scaffold(
            body: TrainingPage(userWeightKg: 75),
          ),
        ),
      ),
    );

    // Trigger async load while TrainingPage is already mounted.
    bloc.add(const TrainingLoadRequested());
    await tester.pumpAndSettle();

    expect(find.text('Fuerza Superior Hoy'), findsOneWidget);
    expect(find.text('Press de banca plano'), findsOneWidget);
  });

  testWidgets(
      'RestCountdownBanner resets on consecutive sets of the same exercise with identical restSeconds',
      (tester) async {
    final repo = _FakeTrainingRepository();
    final bloc = _buildBloc(repo)..add(const TrainingLoadRequested());
    addTearDown(bloc.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: BlocProvider<TrainingBloc>.value(
          value: bloc,
          child: const Scaffold(
            body: TrainingPage(userWeightKg: 75),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('En vivo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar sesión libre'));
    await tester.pumpAndSettle();

    // Log set 1 -> starts 90s timer (01:30), tick 5 seconds -> 01:25.
    await tester.tap(find.text('Registrar serie'));
    await tester.pumpAndSettle();
    expect(find.text('01:30'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('01:25'), findsOneWidget);

    // Log set 2 with same default 90s rest -> must reset timer back to 01:30.
    await tester.tap(find.text('Registrar serie'));
    await tester.pumpAndSettle();
    expect(find.text('01:30'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
