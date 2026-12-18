import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/repositories/anthropometry_repository.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/pages/metabolic_summary_page.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/hydration/domain/entities/hydration_log.dart';
import 'package:fitcore_mobile/features/hydration/domain/repositories/hydration_repository.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/log_water_usecase.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/daily_intake_bloc.dart';

class _ControlledNutritionRepo implements NutritionRepository {
  final Map<String, Completer<DailyIntakeSummary>> pendingByDate = {};
  final Map<String, DailyIntakeSummary> dataByDate = {
    '2026-12-17': const DailyIntakeSummary(
      date: '2026-12-17',
      totalCalories: 1650,
      totalProteinG: 120,
      totalCarbsG: 160,
      totalFatsG: 50,
      meals: [],
      hydrationTotalMl: 1000,
      hydrationTargetMl: 2000,
      hydrationLogs: [],
    ),
    '2026-12-18': const DailyIntakeSummary(
      date: '2026-12-18',
      totalCalories: 900,
      totalProteinG: 70,
      totalCarbsG: 80,
      totalFatsG: 30,
      meals: [],
      hydrationTotalMl: 500,
      hydrationTargetMl: 2000,
      hydrationLogs: [],
    ),
  };

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    final key = date ?? '2026-12-18';
    if (pendingByDate.containsKey(key)) {
      final summary = await pendingByDate[key]!.future;
      return Right(summary);
    }
    return Right(dataByDate[key] ?? DailyIntakeSummary.empty(date: key));
  }

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) async =>
      const Right(null);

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

class _FakeHydrationRepo implements HydrationRepository {
  @override
  Future<Either<Failure, HydrationLog>> logWater({
    required int amountMl,
  }) async {
    return Right(
      HydrationLog(
        id: 'h-1',
        userId: 'u-1',
        amountMl: amountMl,
        loggedAt: DateTime.utc(2026, 12, 17, 10),
        createdAt: DateTime.utc(2026, 12, 17, 10),
      ),
    );
  }
}

class _FixedTz implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'UTC';
}

class _FakeAnthroRepo implements AnthropometryRepository {
  @override
  Future<Either<Failure, BiometricSummary>> getBiometricSummary() =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<WeightLogEntry>>> getWeightHistory({
    int limit = 30,
    int offset = 0,
  }) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, WeightLogEntry>> logWeight(LogWeightParams params) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, BiometricSummary>> upsertBiometricProfile(
    UpsertBiometricProfileParams params,
  ) =>
      throw UnimplementedError();
}

void main() {
  test(
      'DailyIntakeBloc caches visited dates, serves cache hits without skeleton, invalidates on mutation, and clears on logout',
      () async {
    final repo = _ControlledNutritionRepo();
    final bloc = DailyIntakeBloc(
      getDailyIntake: GetDailyIntakeUseCase(repo, _FixedTz()),
      logWater: LogWaterUseCase(_FakeHydrationRepo()),
      deleteMeal: DeleteMealUseCase(repo),
    );
    addTearDown(bloc.close);

    final dec17Completer = Completer<DailyIntakeSummary>();
    repo.pendingByDate['2026-12-17'] = dec17Completer;

    // 1. First visit to Jue 17 -> cache miss emits isSwitchingDay: true.
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-17'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.isSwitchingDay, isTrue);
    expect(bloc.hasCachedDate('2026-12-17'), isFalse);

    dec17Completer.complete(repo.dataByDate['2026-12-17']!);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.isSwitchingDay, isFalse);
    expect(bloc.state.summary.totalCalories, 1650);
    expect(bloc.hasCachedDate('2026-12-17'), isTrue);

    // 2. Visit Vie 18, then return to Jue 17 -> immediate cache hit (no skeleton).
    repo.pendingByDate.remove('2026-12-17');
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-18'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.summary.totalCalories, 900);

    final states = <DailyIntakeState>[];
    final sub = bloc.stream.listen(states.add);
    addTearDown(sub.cancel);

    final revalidateCompleter = Completer<DailyIntakeSummary>();
    repo.pendingByDate['2026-12-17'] = revalidateCompleter;
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-17'));
    await Future<void>.delayed(Duration.zero);

    expect(states.first.isSwitchingDay, isFalse);
    expect(states.first.summary.totalCalories, 1650);

    // Stale-while-revalidate updates state when background fetch returns.
    revalidateCompleter.complete(
      const DailyIntakeSummary(
        date: '2026-12-17',
        totalCalories: 1750,
        totalProteinG: 125,
        totalCarbsG: 165,
        totalFatsG: 52,
        meals: [],
        hydrationTotalMl: 1000,
        hydrationTargetMl: 2000,
        hydrationLogs: [],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.summary.totalCalories, 1750);

    // 3. Logging water refreshes/updates that day's cached entry; explicit invalidation evicts it.
    repo.pendingByDate.remove('2026-12-17');
    repo.dataByDate['2026-12-17'] = const DailyIntakeSummary(
      date: '2026-12-17',
      totalCalories: 1750,
      totalProteinG: 125,
      totalCarbsG: 165,
      totalFatsG: 52,
      meals: [],
      hydrationTotalMl: 1250,
      hydrationTargetMl: 2000,
      hydrationLogs: [],
    );
    bloc.add(const DailyIntakeHydrationAdded(250));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.summary.hydrationTotalMl, 1250);

    bloc.add(const DailyIntakeCacheInvalidated(date: '2026-12-17'));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.hasCachedDate('2026-12-17'), isFalse);

    // 4. Clearing session clears entire cache map.
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-18'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.cacheLength, greaterThan(0));
    bloc.add(const DailyIntakeCacheCleared());
    await Future<void>.delayed(Duration.zero);
    expect(bloc.cacheLength, 0);
  });

  test(
      'DailyIntakeBloc drops out-of-order stale response when user switches dates quickly',
      () async {
    final repo = _ControlledNutritionRepo();
    final bloc = DailyIntakeBloc(
      getDailyIntake: GetDailyIntakeUseCase(repo, _FixedTz()),
      logWater: LogWaterUseCase(_FakeHydrationRepo()),
      deleteMeal: DeleteMealUseCase(repo),
    );
    addTearDown(bloc.close);

    final slowDateACompleter = Completer<DailyIntakeSummary>();
    repo.pendingByDate['2026-12-16'] = slowDateACompleter;

    // Start slow request for date A, then immediately switch to fast date B.
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-16'));
    bloc.add(const DailyIntakeLoadRequested(date: '2026-12-17'));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.selectedDate, '2026-12-17');
    expect(bloc.state.summary.totalCalories, 1650);
    expect(bloc.state.isSwitchingDay, isFalse);

    // Resolve slow date A later -> must NOT overwrite active date B.
    slowDateACompleter.complete(
      const DailyIntakeSummary(
        date: '2026-12-16',
        totalCalories: 2999,
        totalProteinG: 200,
        totalCarbsG: 300,
        totalFatsG: 90,
        meals: [],
        hydrationTotalMl: 1500,
        hydrationTargetMl: 2000,
        hydrationLogs: [],
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.selectedDate, '2026-12-17');
    expect(bloc.state.summary.totalCalories, 1650);
  });

  test('DailyIntakeBloc evicts oldest cached entry when exceeding 60 dates',
      () async {
    final repo = _ControlledNutritionRepo();
    final bloc = DailyIntakeBloc(
      getDailyIntake: GetDailyIntakeUseCase(repo, _FixedTz()),
      logWater: LogWaterUseCase(_FakeHydrationRepo()),
      deleteMeal: DeleteMealUseCase(repo),
    );
    addTearDown(bloc.close);

    final base = DateTime.utc(2026, 1, 1);
    for (var i = 0; i < 65; i++) {
      final d = base.add(Duration(days: i));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      bloc.add(DailyIntakeLoadRequested(date: key));
      await Future<void>.delayed(Duration.zero);
    }
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(bloc.cacheLength, DailyIntakeBloc.maxCacheEntries);
    expect(bloc.hasCachedDate('2026-01-01'), isFalse);
    expect(bloc.hasCachedDate('2026-01-05'), isFalse);
    expect(bloc.hasCachedDate('2026-03-06'), isTrue);
  });

  testWidgets(
      'MetabolicSummaryPage renders skeleton placeholders for calories, hydration, macros, and meals when isSwitchingDay is true',
      (tester) async {
    final user = AuthUser(
      id: 'u-1',
      email: 'a@b.c',
      fullName: 'Ana Pérez',
      authProvider: 'google',
      createdAt: DateTime.utc(2026, 12, 1),
    );
    final summary = BiometricSummary(
      profile: BiometricProfile(
        id: 'b-1',
        userId: 'u-1',
        birthDate: DateTime.utc(1995, 5, 10),
        biologicalSex: BiologicalSex.female,
        heightCm: 165,
        activityLevel: ActivityLevel.moderate,
        goalType: GoalType.maintain,
        updatedAt: DateTime.utc(2026, 12, 1),
      ),
      latestWeight: WeightLogEntry(
        id: 'w-1',
        userId: 'u-1',
        weightKg: 62,
        recordedAt: DateTime.utc(2026, 12, 1),
      ),
      metrics: const MetabolicMetrics(
        ageYears: 31,
        bmi: 22.8,
        bmiCategory: BmiCategory.normal,
        bmr: 1380,
        tdee: 2100,
        targetCalories: 2100,
        macros: MacroTargets(proteinGrams: 130, carbsGrams: 220, fatGrams: 70),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MetabolicSummaryPage(
            user: user,
            summary: summary,
            isSwitchingDay: true,
            weeklyRingsStrip: const Text('RingsStrip'),
            hydrationSection: const Text('HydrationReal'),
            mealsSection: const Text('MealsReal'),
            weightLogBlocFactory: () => WeightLogBloc(
              logWeight: LogWeightUseCase(_FakeAnthroRepo()),
            ),
          ),
        ),
      ),
    );
    expect(find.text('RingsStrip'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('today_day_switch_skeleton')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('today_hydration_skeleton')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('today_macros_skeleton')),
      200,
    );
    expect(
      find.byKey(const ValueKey<String>('today_macros_skeleton')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('today_meals_skeleton')),
      200,
    );
    expect(
      find.byKey(const ValueKey<String>('today_meals_skeleton')),
      findsOneWidget,
    );
    expect(find.text('HydrationReal'), findsNothing);
    expect(find.text('MealsReal'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MetabolicSummaryPage(
            user: user,
            summary: summary,
            isSwitchingDay: false,
            weeklyRingsStrip: const Text('RingsStrip'),
            hydrationSection: const Text('HydrationReal'),
            mealsSection: const Text('MealsReal'),
            weightLogBlocFactory: () => WeightLogBloc(
              logWeight: LogWeightUseCase(_FakeAnthroRepo()),
            ),
          ),
        ),
      ),
    );
    expect(
      find.byKey(const ValueKey<String>('today_day_switch_skeleton')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('today_hydration_skeleton')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('today_macros_skeleton')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('today_meals_skeleton')),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.text('HydrationReal'),
      -200,
    );
    expect(find.text('HydrationReal'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('MealsReal'),
      200,
    );
    expect(find.text('MealsReal'), findsOneWidget);
  });
}
