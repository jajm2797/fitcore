import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/features/hydration/domain/entities/water_reminder.dart';
import 'package:fitcore_mobile/features/hydration/domain/repositories/water_reminder_repository.dart';
import 'package:fitcore_mobile/features/hydration/domain/services/water_reminder_scheduler.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/water_reminder_usecases.dart';
import 'package:fitcore_mobile/features/hydration/presentation/bloc/water_reminder_bloc.dart';
import 'package:fitcore_mobile/features/hydration/presentation/widgets/water_reminder_bottom_sheet.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/food_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/parsed_food_item.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/food_catalog_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_photo_picker.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/food_catalog_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/hydration_card.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';

class _FakeFoodCatalogRepository implements FoodCatalogRepository {
  @override
  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code) async =>
      const Left(NotFoundFailure('No encontrado'));

  @override
  Future<Either<Failure, List<FrequentFood>>> listFrequentFoods({
    int limit = 10,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, NutritionLabelOCR>> extractNutritionLabel(
    String filePath,
  ) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(
    String text,
  ) async =>
      const Right([]);

  final List<FoodItem> catalog = [
    const FoodItem(
      id: 'food-1',
      name: 'Pechuga de pollo a la plancha',
      caloriesPer100g: 165,
      proteinPer100g: 31,
      carbsPer100g: 0,
      fatPer100g: 3.6,
      source: FoodSource.catalog,
    ),
    const FoodItem(
      id: 'food-2',
      name: 'Arepa de harina de maíz',
      caloriesPer100g: 218,
      proteinPer100g: 4.9,
      carbsPer100g: 44.5,
      fatPer100g: 2.1,
      source: FoodSource.catalog,
    ),
  ];

  final List<FavoriteMeal> favorites = [
    FavoriteMeal(
      id: 'fav-1',
      userId: 'user-1',
      mealType: MealType.breakfast,
      name: 'Arepa con queso blanco',
      calories: 350,
      proteinG: 14,
      carbsG: 46,
      fatsG: 12,
      createdAt: DateTime.utc(2026, 12, 14),
    ),
  ];

  @override
  Future<Either<Failure, List<FoodItem>>> searchFoods({
    String query = '',
    int limit = 25,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return Right(List.of(catalog));
    return Right(
      catalog
          .where((f) => f.name.toLowerCase().contains(q))
          .toList(growable: false),
    );
  }

  @override
  Future<Either<Failure, FoodItem>> createFood(CreateFoodParams params) async {
    final created = FoodItem(
      id: 'custom-${catalog.length + 1}',
      userId: 'user-1',
      name: params.name,
      brand: params.brand,
      caloriesPer100g: params.caloriesPer100g,
      proteinPer100g: params.proteinPer100g,
      carbsPer100g: params.carbsPer100g,
      fatPer100g: params.fatPer100g,
      source: FoodSource.custom,
    );
    catalog.insert(0, created);
    return Right(created);
  }

  @override
  Future<Either<Failure, List<FavoriteMeal>>> listFavoriteMeals() async {
    return Right(List.of(favorites));
  }

  @override
  Future<Either<Failure, FavoriteMeal>> createFavoriteMeal(
    CreateFavoriteMealParams params,
  ) async {
    final created = FavoriteMeal(
      id: 'fav-${favorites.length + 1}',
      userId: 'user-1',
      mealType: params.mealType,
      name: params.name,
      calories: params.calories,
      proteinG: params.proteinG,
      carbsG: params.carbsG,
      fatsG: params.fatsG,
      createdAt: DateTime.utc(2026, 12, 14),
    );
    favorites.insert(0, created);
    return Right(created);
  }

  @override
  Future<Either<Failure, void>> deleteFavoriteMeal(String favoriteId) async {
    favorites.removeWhere((f) => f.id == favoriteId);
    return const Right(null);
  }
}

class _FakeNutritionRepo implements NutritionRepository {
  LogMealParams? lastLogged;

  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) async =>
      const Right(null);

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async =>
      const Left(ServerFailure('unused'));

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async =>
      const Right(DailyIntakeSummary.empty());

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) async {
    lastLogged = params;
    return Right(
      MealLog(
        id: 'meal-1',
        userId: 'user-1',
        mealType: params.mealType,
        name: params.name,
        source: params.source,
        calories: params.calories,
        proteinG: params.proteinG,
        carbsG: params.carbsG,
        fatsG: params.fatsG,
        notes: params.notes,
        loggedAt: DateTime.utc(2026, 12, 14),
        createdAt: DateTime.utc(2026, 12, 14),
      ),
    );
  }
}

class _StubPhotoPicker implements MealPhotoPicker {
  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async => null;
}

class _FakeWaterReminderRepo implements WaterReminderRepository {
  WaterReminder stored = const WaterReminder(
    userId: 'user-1',
    startMinute: 480,
    endMinute: 1260,
    intervalMinutes: 60,
    isEnabled: false,
  );

  @override
  Future<Either<Failure, WaterReminder>> getReminder() async => Right(stored);

  @override
  Future<Either<Failure, WaterReminder>> upsertReminder(
    UpsertWaterReminderParams params,
  ) async {
    stored = WaterReminder(
      userId: 'user-1',
      startMinute: params.startMinute,
      endMinute: params.endMinute,
      intervalMinutes: params.intervalMinutes,
      isEnabled: params.isEnabled,
      updatedAt: DateTime.utc(2026, 12, 14),
    );
    return Right(stored);
  }
}

class _SpyWaterReminderScheduler implements WaterReminderScheduler {
  int syncCount = 0;
  int cancelTodayCount = 0;
  bool lastGoalReached = false;
  bool permissionToReturn = true;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelTodayRemaining({DateTime? now}) async {
    cancelTodayCount++;
  }

  @override
  Future<bool> requestPermissions() async => permissionToReturn;

  @override
  Future<void> syncSchedule({
    required WaterReminder reminder,
    required int consumedMl,
    required int targetMl,
    DateTime? now,
  }) async {
    syncCount++;
    lastGoalReached = targetMl > 0 && consumedMl >= targetMl;
    if (lastGoalReached) {
      await cancelTodayRemaining(now: now);
    }
  }
}

void main() {
  group('FoodItem proportional gram calculation', () {
    const chicken = FoodItem(
      id: 'food-1',
      name: 'Pechuga de pollo',
      caloriesPer100g: 165,
      proteinPer100g: 31,
      carbsPer100g: 0,
      fatPer100g: 3.6,
      source: FoodSource.catalog,
    );

    test('computes proportional calories and macros for 150g', () {
      final portion = chicken.calculateForGrams(150);
      expect(portion.grams, 150);
      expect(portion.calories, 247.5);
      expect(portion.proteinG, 46.5);
      expect(portion.carbsG, 0);
      expect(portion.fatsG, 5.4);
    });

    test('rejects invalid gram amounts', () {
      expect(() => chicken.calculateForGrams(0), throwsArgumentError);
      expect(() => chicken.calculateForGrams(-50), throwsArgumentError);
      expect(() => chicken.calculateForGrams(5001), throwsArgumentError);
      expect(() => chicken.calculateForGrams(double.nan), throwsArgumentError);
    });
  });

  group('WaterReminderBloc auto-pause when daily water goal is met', () {
    test('cancels today remaining reminders once consumedMl >= targetMl', () async {
      final repo = _FakeWaterReminderRepo();
      final scheduler = _SpyWaterReminderScheduler();
      final bloc = WaterReminderBloc(
        getReminder: GetWaterReminderUseCase(repo),
        upsertReminder: UpsertWaterReminderUseCase(repo),
        scheduler: scheduler,
      );

      bloc.add(
        const WaterReminderSaved(
          params: UpsertWaterReminderParams(
            startMinute: 480,
            endMinute: 1260,
            intervalMinutes: 60,
            isEnabled: true,
          ),
          consumedMl: 1000,
          targetMl: 2000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(scheduler.syncCount, 1);
      expect(scheduler.lastGoalReached, isFalse);
      expect(scheduler.cancelTodayCount, 0);

      // User reaches daily hydration goal (2000 / 2000 ml).
      bloc.add(
        const WaterReminderHydrationProgressChanged(
          consumedMl: 2000,
          targetMl: 2000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(scheduler.syncCount, 2);
      expect(scheduler.lastGoalReached, isTrue);
      expect(scheduler.cancelTodayCount, 1);

      await bloc.close();
    });

    test(
      'preserves confirmed hydration progress if LoadRequested finishes after ProgressChanged',
      () async {
        final repo = _FakeWaterReminderRepo()
          ..stored = const WaterReminder(
            userId: 'user-1',
            startMinute: 480,
            endMinute: 1260,
            intervalMinutes: 60,
            isEnabled: true,
          );
        final scheduler = _SpyWaterReminderScheduler();
        final bloc = WaterReminderBloc(
          getReminder: GetWaterReminderUseCase(repo),
          upsertReminder: UpsertWaterReminderUseCase(repo),
          scheduler: scheduler,
        );

        bloc.add(
          const WaterReminderHydrationProgressChanged(
            consumedMl: 2500,
            targetMl: 2000,
          ),
        );
        bloc.add(
          const WaterReminderLoadRequested(
            consumedMl: 0,
            targetMl: 2000,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(scheduler.lastGoalReached, isTrue);
        expect(scheduler.cancelTodayCount, 2);

        await bloc.close();
      },
    );
  });

  group('MealLogBottomSheet catalog & favorites widget tests', () {
    testWidgets(
      'selects catalog food, previews 150g macros, and logs meal',
      (tester) async {
        final foodRepo = _FakeFoodCatalogRepository();
        final nutritionRepo = _FakeNutritionRepo();

        final catalogBloc = FoodCatalogBloc(
          searchFoods: SearchFoodsUseCase(foodRepo),
          createFood: CreateFoodUseCase(foodRepo),
          listFavorites: ListFavoriteMealsUseCase(foodRepo),
          createFavorite: CreateFavoriteMealUseCase(foodRepo),
          deleteFavorite: DeleteFavoriteMealUseCase(foodRepo),
        )..add(const FoodCatalogOpened());

        final mealBloc = MealEntryBloc(
          estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
          logMeal: LogMealUseCase(nutritionRepo),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: MultiBlocProvider(
                providers: [
                  BlocProvider<FoodCatalogBloc>.value(value: catalogBloc),
                  BlocProvider<MealEntryBloc>.value(value: mealBloc),
                ],
                child: MealLogBottomSheet(photoPicker: _StubPhotoPicker()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select Pechuga de pollo a la plancha.
        await tester.tap(find.text('Pechuga de pollo a la plancha'));
        await tester.pumpAndSettle();

        // Enter 150g and verify live proportional preview (248 kcal, 46.5 g protein).
        await tester.ensureVisible(find.text('150 g'));
        await tester.tap(find.text('150 g'));
        await tester.pumpAndSettle();
        expect(find.text('248 kcal'), findsOneWidget);
        expect(find.textContaining('Prot 46.5 g'), findsOneWidget);

        await tester.ensureVisible(find.text('Registrar porción'));
        await tester.tap(find.text('Registrar porción'));
        await tester.pumpAndSettle();

        expect(
          nutritionRepo.lastLogged?.name,
          'Pechuga de pollo a la plancha (150 g)',
        );
        expect(nutritionRepo.lastLogged?.calories, 247.5);
      },
    );

    testWidgets(
      'one-tap logs favorite meal from Favoritos tab',
      (tester) async {
        final foodRepo = _FakeFoodCatalogRepository();
        final nutritionRepo = _FakeNutritionRepo();

        final catalogBloc = FoodCatalogBloc(
          searchFoods: SearchFoodsUseCase(foodRepo),
          createFood: CreateFoodUseCase(foodRepo),
          listFavorites: ListFavoriteMealsUseCase(foodRepo),
          createFavorite: CreateFavoriteMealUseCase(foodRepo),
          deleteFavorite: DeleteFavoriteMealUseCase(foodRepo),
        )..add(const FoodCatalogOpened());

        final mealBloc = MealEntryBloc(
          estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
          logMeal: LogMealUseCase(nutritionRepo),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: MultiBlocProvider(
                providers: [
                  BlocProvider<FoodCatalogBloc>.value(value: catalogBloc),
                  BlocProvider<MealEntryBloc>.value(value: mealBloc),
                ],
                child: MealLogBottomSheet(photoPicker: _StubPhotoPicker()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Favoritos'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Arepa con queso blanco'), findsOneWidget);
        await tester.tap(find.text('Registrar'));
        await tester.pumpAndSettle();

        expect(nutritionRepo.lastLogged?.name, 'Arepa con queso blanco');
        expect(nutritionRepo.lastLogged?.mealType, MealType.breakfast);
        expect(nutritionRepo.lastLogged?.calories, 350);
      },
    );

    testWidgets(
      'WaterReminderBottomSheet saves interval and enabled state',
      (tester) async {
        final repo = _FakeWaterReminderRepo();
        final scheduler = _SpyWaterReminderScheduler();
        final bloc = WaterReminderBloc(
          getReminder: GetWaterReminderUseCase(repo),
          upsertReminder: UpsertWaterReminderUseCase(repo),
          scheduler: scheduler,
        )..add(
            const WaterReminderLoadRequested(consumedMl: 500, targetMl: 2000),
          );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: BlocProvider<WaterReminderBloc>.value(
                value: bloc,
                child: const WaterReminderBottomSheet(
                  consumedMl: 500,
                  targetMl: 2000,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Toggle switch on and pick 90 min interval.
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        await tester.tap(find.text('90 min'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Guardar recordatorios'));
        await tester.tap(find.text('Guardar recordatorios'));
        await tester.pumpAndSettle();

        expect(repo.stored.isEnabled, isTrue);
        expect(repo.stored.intervalMinutes, 90);
      },
    );

    testWidgets(
      'HydrationCard renders single reminder icon without overflow on compact 360px viewport',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: HydrationCard(
                  consumedMl: 1250,
                  targetMl: 2500,
                  isMutating: false,
                  onQuickAdd: (_) {},
                  onReminderSettingsTap: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byIcon(Icons.notifications_active_outlined),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'WaterReminderBottomSheet opens time picker safely when endMinute is 1440 (24:00)',
      (tester) async {
        final repo = _FakeWaterReminderRepo()
          ..stored = const WaterReminder(
            userId: 'user-1',
            startMinute: 480,
            endMinute: 1440,
            intervalMinutes: 60,
            isEnabled: true,
          );
        final scheduler = _SpyWaterReminderScheduler();
        final bloc = WaterReminderBloc(
          getReminder: GetWaterReminderUseCase(repo),
          upsertReminder: UpsertWaterReminderUseCase(repo),
          scheduler: scheduler,
        )..add(
            const WaterReminderLoadRequested(consumedMl: 500, targetMl: 2000),
          );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: BlocProvider<WaterReminderBloc>.value(
                value: bloc,
                child: const WaterReminderBottomSheet(
                  consumedMl: 500,
                  targetMl: 2000,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('24:00'), findsOneWidget);
        await tester.tap(find.text('24:00'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TimePickerDialog), findsOneWidget);
      },
    );
  });
}
