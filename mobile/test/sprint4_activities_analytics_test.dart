import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/features/activities/domain/entities/activity_entities.dart';
import 'package:fitcore_mobile/features/activities/domain/repositories/activities_repository.dart';
import 'package:fitcore_mobile/features/activities/domain/usecases/activities_usecases.dart';
import 'package:fitcore_mobile/features/activities/presentation/bloc/daily_activities_bloc.dart';
import 'package:fitcore_mobile/features/analytics/domain/entities/analytics_entities.dart';
import 'package:fitcore_mobile/features/analytics/domain/repositories/analytics_repository.dart';
import 'package:fitcore_mobile/features/analytics/domain/usecases/get_progress_analytics_usecase.dart';
import 'package:fitcore_mobile/features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/log_water_usecase.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_bloc_and_interceptor_test.dart';
import 'nutrition_bloc_test.dart';

class _FakeTimezoneProvider implements TimezoneProvider {
  _FakeTimezoneProvider(this.tz);

  final String tz;

  @override
  Future<String> getLocalTimezone() async => tz;
}

class _FakeActivitiesRepository implements ActivitiesRepository {
  _FakeActivitiesRepository({List<ActivityLog>? initial})
      : _items = List<ActivityLog>.from(initial ?? const []);

  final List<ActivityLog> _items;
  String? lastRequestedTz;
  String? lastRequestedDate;
  bool failNextDelete = false;

  @override
  Future<Either<Failure, DailyActivitySummary>> getDailyActivities({
    String? date,
    String? tz,
  }) async {
    lastRequestedDate = date;
    lastRequestedTz = tz;
    final totalBurned =
        _items.fold<double>(0, (sum, e) => sum + e.caloriesBurned);
    final totalMinutes =
        _items.fold<int>(0, (sum, e) => sum + e.durationMinutes);
    return Right(
      DailyActivitySummary(
        date: date ?? '2026-12-14',
        totalCaloriesBurned: totalBurned,
        totalDurationMinutes: totalMinutes,
        activities: List<ActivityLog>.unmodifiable(_items),
      ),
    );
  }

  @override
  Future<Either<Failure, ActivityLog>> logActivity(
    LogActivityParams params,
  ) async {
    final now = DateTime.utc(2026, 12, 14, 18, 0);
    final created = ActivityLog(
      id: 'act-${_items.length + 1}',
      userId: 'user-1',
      activityType: params.activityType,
      title: params.title,
      durationMinutes: params.durationMinutes,
      caloriesBurned: params.caloriesBurned,
      notes: params.notes,
      performedAt: params.performedAt ?? now,
      createdAt: now,
    );
    _items.insert(0, created);
    return Right(created);
  }

  @override
  Future<Either<Failure, void>> deleteActivity(String activityId) async {
    if (failNextDelete) {
      failNextDelete = false;
      return const Left(ServerFailure('No se pudo eliminar la actividad.'));
    }
    _items.removeWhere((e) => e.id == activityId);
    return const Right(null);
  }
}

class _FakeAnalyticsRepository implements AnalyticsRepository {
  _FakeAnalyticsRepository({this.emptyData = false});

  final bool emptyData;
  int? lastRequestedDays;
  String? lastRequestedTz;
  bool failNext = false;

  @override
  Future<Either<Failure, WeeklyAdherenceReport>> getWeeklyAdherence({
    String? tz,
  }) async {
    return Right(
      WeeklyAdherenceReport(
        timezone: tz ?? 'UTC',
        startDate: '2026-12-08',
        endDate: '2026-12-14',
        calorieAdherencePct: 0,
        hydrationAdherencePct: 0,
        trainingSessionsCompleted: 0,
        trainingSessionsPlanned: 0,
        trainingAdherencePct: 0,
        wearableSummary: const WearableWeeklySummary.empty(),
        plateau: const PlateauAlert.none(),
      ),
    );
  }

  @override
  Future<Either<Failure, ProgressAnalytics>> getProgress({
    required int days,
    String? tz,
  }) async {
    lastRequestedDays = days;
    lastRequestedTz = tz;
    if (failNext) {
      failNext = false;
      return const Left(ServerFailure('Error temporal de analítica.'));
    }
    if (emptyData) {
      return Right(
        ProgressAnalytics(
          days: days,
          timezone: tz ?? 'UTC',
          weightTrend: const [],
          calorieSeries: List.generate(
            days,
            (i) => DailyCalorieAdherencePoint(
              date: '2026-12-${(i % 28 + 1).toString().padLeft(2, '0')}',
              caloriesConsumed: 0,
              caloriesBurned: 0,
              caloriesTarget: 2100,
            ),
          ),
        ),
      );
    }
    return Right(
      ProgressAnalytics(
        days: days,
        timezone: tz ?? 'UTC',
        weightTrend: [
          WeightTrendPoint(
            date: '2026-12-10',
            weightKg: 81.2,
            bmi: 25.3,
            recordedAt: DateTime.utc(2026, 12, 10),
          ),
          WeightTrendPoint(
            date: '2026-12-14',
            weightKg: 80.0,
            bmi: 24.9,
            recordedAt: DateTime.utc(2026, 12, 14),
          ),
        ],
        calorieSeries: [
          const DailyCalorieAdherencePoint(
            date: '2026-12-13',
            caloriesConsumed: 1950,
            caloriesBurned: 300,
            caloriesTarget: 2100,
          ),
          const DailyCalorieAdherencePoint(
            date: '2026-12-14',
            caloriesConsumed: 2200,
            caloriesBurned: 420,
            caloriesTarget: 2100,
          ),
        ],
      ),
    );
  }
}

class _TzCapturingNutritionRepo implements NutritionRepository {
  String? lastTz;

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    lastTz = tz;
    return const Right(DailyIntakeSummary.empty(date: '2026-12-14'));
  }

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async =>
      const Right([]);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
  }

  group('Timezone rollover & BLoC unit tests', () {
    test('Use cases forward device IANA timezone to repositories', () async {
      const tz = 'America/Caracas';
      final tzProvider = _FakeTimezoneProvider(tz);
      final nutritionRepo = _TzCapturingNutritionRepo();
      final activitiesRepo = _FakeActivitiesRepository();
      final analyticsRepo = _FakeAnalyticsRepository();

      await GetDailyIntakeUseCase(nutritionRepo, tzProvider)();
      await GetDailyActivitiesUseCase(activitiesRepo, tzProvider)();
      await GetProgressAnalyticsUseCase(analyticsRepo, tzProvider)(
        range: AnalyticsRange.d14,
      );

      expect(nutritionRepo.lastTz, tz);
      expect(activitiesRepo.lastRequestedTz, tz);
      expect(analyticsRepo.lastRequestedTz, tz);
      expect(analyticsRepo.lastRequestedDays, 14);
    });

    test('DailyActivitiesBloc supports submit and confirmDismiss rollback',
        () async {
      final repo = _FakeActivitiesRepository(
        initial: [
          ActivityLog(
            id: 'act-seed',
            userId: 'user-1',
            activityType: ActivityType.cardio,
            title: 'Trote suave',
            durationMinutes: 30,
            caloriesBurned: 260,
            performedAt: DateTime.utc(2026, 12, 14, 12),
            createdAt: DateTime.utc(2026, 12, 14, 12),
          ),
        ],
      );
      final bloc = DailyActivitiesBloc(
        getDailyActivities: GetDailyActivitiesUseCase(
          repo,
          _FakeTimezoneProvider('America/Caracas'),
        ),
        logActivity: LogActivityUseCase(repo),
        deleteActivity: DeleteActivityUseCase(repo),
      );
      addTearDown(bloc.close);

      bloc.add(const DailyActivitiesLoadRequested());
      await bloc.stream.firstWhere((s) => !s.isLoading);
      expect(bloc.state.summary.activities.length, 1);

      // Failed delete returns false to Completer and preserves item (rollback).
      repo.failNextDelete = true;
      final failCompleter = Completer<bool>();
      bloc.add(
        DailyActivityDeleted('act-seed', resultCompleter: failCompleter),
      );
      expect(await failCompleter.future, isFalse);
      expect(bloc.state.summary.activities.length, 1);
      expect(bloc.state.errorMessage, isNotNull);

      // Successful delete returns true and removes item.
      final okCompleter = Completer<bool>();
      bloc.add(
        DailyActivityDeleted('act-seed', resultCompleter: okCompleter),
      );
      expect(await okCompleter.future, isTrue);
      expect(bloc.state.summary.activities, isEmpty);
      expect(bloc.state.summary.totalCaloriesBurned, 0);
    });

    test('ProgressAnalyticsBloc loads default 30D and switches ranges',
        () async {
      final repo = _FakeAnalyticsRepository();
      final bloc = ProgressAnalyticsBloc(
        getProgressAnalytics: GetProgressAnalyticsUseCase(
          repo,
          _FakeTimezoneProvider('America/Caracas'),
        ),
      );
      addTearDown(bloc.close);

      bloc.add(const ProgressAnalyticsLoadRequested());
      await bloc.stream.firstWhere((s) => !s.isLoading);
      expect(bloc.state.selectedRange, AnalyticsRange.d30);
      expect(repo.lastRequestedDays, 30);

      bloc.add(const ProgressAnalyticsLoadRequested(range: AnalyticsRange.d7));
      await bloc.stream.firstWhere((s) => !s.isLoading);
      expect(bloc.state.selectedRange, AnalyticsRange.d7);
      expect(repo.lastRequestedDays, 7);
    });
  });

  group('Dashboard shell, activities, and charts widget tests', () {
    Widget buildSprint4App({
      required AuthBloc authBloc,
      required FakeAnthropometryRepository anthroRepo,
      required _FakeActivitiesRepository activitiesRepo,
      required _FakeAnalyticsRepository analyticsRepo,
    }) {
      final nutritionRepo = FakeNutritionRepository();
      final hydrationRepo = FakeHydrationRepository(nutritionRepo);
      final tzProvider = _FakeTimezoneProvider('America/Caracas');

      return FitCoreApp(
        authBloc: authBloc,
        onboardingBlocFactory: () => OnboardingBloc(
          upsertBiometricProfile: UpsertBiometricProfileUseCase(anthroRepo),
        ),
        weightLogBlocFactory: () => WeightLogBloc(
          logWeight: LogWeightUseCase(anthroRepo),
        ),
        dailyIntakeBlocFactory: () => DailyIntakeBloc(
          getDailyIntake: GetDailyIntakeUseCase(nutritionRepo, tzProvider),
          logWater: LogWaterUseCase(hydrationRepo),
          deleteMeal: DeleteMealUseCase(nutritionRepo),
        ),
        mealEntryBlocFactory: () => MealEntryBloc(
          estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
          logMeal: LogMealUseCase(nutritionRepo),
        ),
        dailyActivitiesBlocFactory: () => DailyActivitiesBloc(
          getDailyActivities:
              GetDailyActivitiesUseCase(activitiesRepo, tzProvider),
          logActivity: LogActivityUseCase(activitiesRepo),
          deleteActivity: DeleteActivityUseCase(activitiesRepo),
        ),
        progressAnalyticsBlocFactory: () => ProgressAnalyticsBloc(
          getProgressAnalytics:
              GetProgressAnalyticsUseCase(analyticsRepo, tzProvider),
        ),
      );
    }

    testWidgets(
      'Logs activity from modal, handles delete rollback, and renders Progreso charts',
      (WidgetTester tester) async {
        final authRepo = FakeAuthRepository()
          ..restoreResult = Right(sampleAuthUser());
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final activitiesRepo = _FakeActivitiesRepository();
        final analyticsRepo = _FakeAnalyticsRepository();

        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          signOut: SignOutUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
        )..add(const AuthSessionChecked());
        addTearDown(authBloc.close);

        await tester.pumpWidget(
          buildSprint4App(
            authBloc: authBloc,
            anthroRepo: anthroRepo,
            activitiesRepo: activitiesRepo,
            analyticsRepo: analyticsRepo,
          ),
        );
        await settle(tester);

        // Tap "Registrar actividad" quick action.
        await tester.tap(find.text('Registrar actividad'));
        await settle(tester);

        expect(find.text('Guardar actividad'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Título de la sesión'),
          'Spinning Intenso',
        );
        final saveBtn = find.text('Guardar actividad');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await settle(tester);

        final savedTitle = find.text('Spinning Intenso');
        await tester.scrollUntilVisible(
          savedTitle,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
        expect(savedTitle, findsOneWidget);
        expect(find.text('300 kcal quemadas'), findsOneWidget);

        // Delete failure triggers rollback (activity stays visible).
        activitiesRepo.failNextDelete = true;
        final deleteBtn = find.byTooltip('Eliminar actividad');
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await settle(tester);
        expect(find.text('Spinning Intenso'), findsOneWidget);

        // Switch to Progreso tab and verify fl_chart widgets & range chips.
        await tester.tap(find.text('Progreso'));
        await settle(tester);
        expect(find.text('Tendencia de peso'), findsOneWidget);
        expect(find.text('Adherencia calórica'), findsOneWidget);
        expect(find.byType(LineChart), findsOneWidget);
        expect(find.byType(BarChart), findsOneWidget);

        await tester.tap(find.text('7D'));
        await settle(tester);
        expect(analyticsRepo.lastRequestedDays, 7);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Renders Progreso empty states on compact 375x667 viewport with reduced motion',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final authRepo = FakeAuthRepository()
          ..restoreResult = Right(sampleAuthUser());
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final activitiesRepo = _FakeActivitiesRepository();
        final analyticsRepo = _FakeAnalyticsRepository(emptyData: true);

        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          signOut: SignOutUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
        )..add(const AuthSessionChecked());
        addTearDown(authBloc.close);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: buildSprint4App(
              authBloc: authBloc,
              anthroRepo: anthroRepo,
              activitiesRepo: activitiesRepo,
              analyticsRepo: analyticsRepo,
            ),
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Progreso'));
        await settle(tester);

        expect(
          find.textContaining('Sin registros de peso en este período'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Sin registros calóricos en este período'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Pull-to-refresh on ProgressAnalyticsPage completes cleanly with identical data and after prior error',
      (WidgetTester tester) async {
        final authRepo = FakeAuthRepository()
          ..restoreResult = Right(sampleAuthUser());
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final activitiesRepo = _FakeActivitiesRepository();
        final analyticsRepo = _FakeAnalyticsRepository();

        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          signOut: SignOutUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
        )..add(const AuthSessionChecked());
        addTearDown(authBloc.close);

        await tester.pumpWidget(
          buildSprint4App(
            authBloc: authBloc,
            anthroRepo: anthroRepo,
            activitiesRepo: activitiesRepo,
            analyticsRepo: analyticsRepo,
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Progreso'));
        await settle(tester);
        expect(find.text('Tendencia de peso'), findsOneWidget);

        // 1. Pull-to-refresh when backend returns identical data must complete cleanly.
        final progressList = find.byType(ListView).last;
        await tester.fling(progressList, const Offset(0, 320), 1000);
        await settle(tester);
        expect(find.text('Tendencia de peso'), findsOneWidget);

        // 2. Prior error state followed by pull-to-refresh with recovery must also complete cleanly.
        analyticsRepo.failNext = true;
        await tester.tap(find.text('7D'));
        await settle(tester);
        expect(find.text('Error temporal de analítica.'), findsOneWidget);

        await tester.fling(progressList, const Offset(0, 320), 1000);
        await settle(tester);
        expect(find.text('Error temporal de analítica.'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
