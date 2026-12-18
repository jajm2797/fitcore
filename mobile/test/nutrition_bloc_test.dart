import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/features/hydration/domain/entities/hydration_log.dart';
import 'package:fitcore_mobile/features/hydration/domain/repositories/hydration_repository.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/log_water_usecase.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeNutritionRepository implements NutritionRepository {
  DailyIntakeSummary summary = DailyIntakeSummary(
    date: '2026-12-14',
    totalCalories: 550,
    totalProteinG: 45,
    totalCarbsG: 60,
    totalFatsG: 12,
    meals: [
      MealLog(
        id: 'meal-1',
        userId: 'user-1',
        mealType: MealType.lunch,
        name: 'Pollo con arroz',
        source: MealSource.manual,
        calories: 550,
        proteinG: 45,
        carbsG: 60,
        fatsG: 12,
        loggedAt: DateTime.utc(2026, 12, 14, 13),
        createdAt: DateTime.utc(2026, 12, 14, 13),
      ),
    ],
    hydrationTotalMl: 500,
    hydrationTargetMl: 2450,
    hydrationLogs: const [],
  );

  MealEstimate nextEstimate = const MealEstimate(
    name: 'Bowl de salmón',
    calories: 620,
    proteinG: 42,
    carbsG: 54,
    fatsG: 24,
    confidence: 'high',
    notes: 'Salmón, arroz y aguacate',
  );

  Failure? estimateFailure;
  Failure? deleteFailure;
  LogMealParams? lastLoggedParams;

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    return Right(summary);
  }

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) async {
    lastLoggedParams = params;
    final created = MealLog(
      id: 'meal-${summary.meals.length + 1}',
      userId: 'user-1',
      mealType: params.mealType,
      name: params.name,
      source: params.source,
      calories: params.calories,
      proteinG: params.proteinG,
      carbsG: params.carbsG,
      fatsG: params.fatsG,
      notes: params.notes,
      loggedAt: DateTime.utc(2026, 12, 14, 15),
      createdAt: DateTime.utc(2026, 12, 14, 15),
    );
    final updatedMeals = [created, ...summary.meals];
    summary = DailyIntakeSummary(
      date: summary.date,
      totalCalories: summary.totalCalories + params.calories,
      totalProteinG: summary.totalProteinG + params.proteinG,
      totalCarbsG: summary.totalCarbsG + params.carbsG,
      totalFatsG: summary.totalFatsG + params.fatsG,
      meals: updatedMeals,
      hydrationTotalMl: summary.hydrationTotalMl,
      hydrationTargetMl: summary.hydrationTargetMl,
      hydrationLogs: summary.hydrationLogs,
    );
    return Right(created);
  }

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) async {
    if (deleteFailure != null) {
      return Left(deleteFailure!);
    }
    final removed = summary.meals.firstWhere((m) => m.id == mealId);
    final remaining = summary.meals.where((m) => m.id != mealId).toList();
    summary = DailyIntakeSummary(
      date: summary.date,
      totalCalories: summary.totalCalories - removed.calories,
      totalProteinG: summary.totalProteinG - removed.proteinG,
      totalCarbsG: summary.totalCarbsG - removed.carbsG,
      totalFatsG: summary.totalFatsG - removed.fatsG,
      meals: remaining,
      hydrationTotalMl: summary.hydrationTotalMl,
      hydrationTargetMl: summary.hydrationTargetMl,
      hydrationLogs: summary.hydrationLogs,
    );
    return const Right(null);
  }

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async {
    if (estimateFailure != null) {
      return Left(estimateFailure!);
    }
    return Right(nextEstimate);
  }
}

class FakeHydrationRepository implements HydrationRepository {
  FakeHydrationRepository(this._nutritionRepo);

  final FakeNutritionRepository _nutritionRepo;

  @override
  Future<Either<Failure, HydrationLog>> logWater({
    required int amountMl,
  }) async {
    final s = _nutritionRepo.summary;
    final entry = HydrationLog(
      id: 'hyd-${s.hydrationLogs.length + 1}',
      userId: 'user-1',
      amountMl: amountMl,
      loggedAt: DateTime.utc(2026, 12, 14, 14),
      createdAt: DateTime.utc(2026, 12, 14, 14),
    );
    _nutritionRepo.summary = DailyIntakeSummary(
      date: s.date,
      totalCalories: s.totalCalories,
      totalProteinG: s.totalProteinG,
      totalCarbsG: s.totalCarbsG,
      totalFatsG: s.totalFatsG,
      meals: s.meals,
      hydrationTotalMl: s.hydrationTotalMl + amountMl,
      hydrationTargetMl: s.hydrationTargetMl,
      hydrationLogs: [entry, ...s.hydrationLogs],
    );
    return Right(entry);
  }
}

void main() {
  test('DailyIntakeBloc loads summary, adds hydration, and deletes meal', () async {
    final nutritionRepo = FakeNutritionRepository();
    final hydrationRepo = FakeHydrationRepository(nutritionRepo);

    final bloc = DailyIntakeBloc(
      getDailyIntake: GetDailyIntakeUseCase(nutritionRepo),
      logWater: LogWaterUseCase(hydrationRepo),
      deleteMeal: DeleteMealUseCase(nutritionRepo),
    );
    addTearDown(bloc.close);

    bloc.add(const DailyIntakeLoadRequested());
    await expectLater(
      bloc.stream,
      emitsThrough(
        predicate<DailyIntakeState>(
          (s) => !s.isLoading && s.summary.totalCalories == 550,
        ),
      ),
    );

    bloc.add(const DailyIntakeHydrationAdded(250));
    await expectLater(
      bloc.stream,
      emitsThrough(
        predicate<DailyIntakeState>(
          (s) => !s.isMutating && s.summary.hydrationTotalMl == 750,
        ),
      ),
    );

    final failedDeleteCompleter = Completer<bool>();
    nutritionRepo.deleteFailure = const ServerFailure('Error al eliminar');
    bloc.add(
      DailyIntakeMealDeleted('meal-1', resultCompleter: failedDeleteCompleter),
    );
    expect(await failedDeleteCompleter.future, isFalse);

    nutritionRepo.deleteFailure = null;
    final successDeleteCompleter = Completer<bool>();
    bloc.add(
      DailyIntakeMealDeleted('meal-1', resultCompleter: successDeleteCompleter),
    );
    expect(await successDeleteCompleter.future, isTrue);
    expect(bloc.state.summary.meals, isEmpty);
    expect(bloc.state.summary.totalCalories, 0);
  });

  test('MealEntryBloc estimates from photo and submits meal', () async {
    final nutritionRepo = FakeNutritionRepository();
    final bloc = MealEntryBloc(
      estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
      logMeal: LogMealUseCase(nutritionRepo),
    );
    addTearDown(bloc.close);

    bloc.add(const MealPhotoEstimateRequested(filePath: '/tmp/bowl.jpg'));
    await expectLater(
      bloc.stream,
      emitsInOrder([
        isA<MealEntryEstimating>(),
        predicate<MealEntryState>(
          (s) => s is MealEntryEstimated && s.estimate.name == 'Bowl de salmón',
        ),
      ]),
    );

    bloc.add(
      const MealLogSubmitted(
        LogMealParams(
          mealType: MealType.dinner,
          name: 'Bowl de salmón',
          source: MealSource.aiPhoto,
          calories: 650,
          proteinG: 42,
          carbsG: 54,
          fatsG: 24,
        ),
      ),
    );
    await expectLater(
      bloc.stream,
      emitsInOrder([
        isA<MealEntrySubmitting>(),
        predicate<MealEntryState>(
          (s) => s is MealEntrySuccess && s.meal.calories == 650,
        ),
      ]),
    );
  });
}
