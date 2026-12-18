import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/core/widgets/speed_dial_fab.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/food_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/meal_schedule.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/parsed_food_item.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/recipe.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/food_catalog_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/meal_schedule_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/recipe_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_photo_picker.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_schedule_notification_service.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/voice_input_service.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_schedule_cubit.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/recipes_cubit.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/copy_meals_bottom_sheet.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/create_recipe_bottom_sheet.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/meal_schedules_bottom_sheet.dart';

class _FakePhotoPicker implements MealPhotoPicker {
  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async => null;
}

class _FakeVoiceInputService implements VoiceInputService {
  bool _listening = false;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<void> startListening({
    required void Function(String recognizedText, bool isFinal) onResult,
    void Function(String message)? onError,
    void Function()? onDone,
  }) async {
    _listening = true;
    onResult('Una arepa con queso', true);
    _listening = false;
    onDone?.call();
  }

  @override
  Future<void> stopListening() async => _listening = false;

  @override
  Future<void> cancel() async => _listening = false;
}

class _FakeFoodCatalogRepo implements FoodCatalogRepository {
  String? lastParsedText;

  @override
  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(
    String text,
  ) async {
    lastParsedText = text;
    return const Right([
      ParsedFoodItem(
        name: 'Arepa asada',
        grams: 120,
        kcal: 260,
        proteinG: 6.5,
        carbsG: 48,
        fatG: 3.5,
        confidence: 'high',
      ),
    ]);
  }

  @override
  Future<Either<Failure, List<FoodItem>>> searchFoods({
    String query = '',
    int limit = 25,
  }) async =>
      const Right([]);

  @override
  Future<Either<Failure, FoodItem>> createFood(CreateFoodParams params) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, List<FavoriteMeal>>> listFavoriteMeals() async =>
      const Right([]);

  @override
  Future<Either<Failure, FavoriteMeal>> createFavoriteMeal(
    CreateFavoriteMealParams params,
  ) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, void>> deleteFavoriteMeal(String favoriteId) async =>
      const Right(null);

  @override
  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code) async =>
      const Left(ServerFailure());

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
}

class _FakeNutritionRepo implements NutritionRepository {
  final List<LogMealParams> loggedMeals = [];
  String? lastCopySourceDate;
  String? lastCopyTargetDate;

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async {
    return Right(
      DailyIntakeSummary(
        date: date ?? '2026-12-17',
        totalCalories: 350,
        totalProteinG: 20,
        totalCarbsG: 40,
        totalFatsG: 10,
        meals: [
          MealLog(
            id: 'm1',
            userId: 'u1',
            mealType: MealType.breakfast,
            name: 'Avena con fruta',
            source: MealSource.manual,
            calories: 350,
            proteinG: 20,
            carbsG: 40,
            fatsG: 10,
            loggedAt: DateTime(2026, 12, 17, 8),
            createdAt: DateTime(2026, 12, 17, 8),
          ),
        ],
        hydrationTotalMl: 0,
        hydrationTargetMl: 2000,
        hydrationLogs: const [],
      ),
    );
  }

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) async {
    loggedMeals.add(params);
    return Right(
      MealLog(
        id: 'new-${loggedMeals.length}',
        userId: 'u1',
        mealType: params.mealType,
        name: params.name,
        source: params.source,
        calories: params.calories,
        proteinG: params.proteinG,
        carbsG: params.carbsG,
        fatsG: params.fatsG,
        loggedAt: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async {
    lastCopySourceDate = sourceDate;
    lastCopyTargetDate = targetDate;
    return Right([
      MealLog(
        id: 'copied-1',
        userId: 'u1',
        mealType: MealType.breakfast,
        name: 'Avena con fruta',
        source: MealSource.manual,
        calories: 350,
        proteinG: 20,
        carbsG: 40,
        fatsG: 10,
        loggedAt: DateTime(2026, 12, 18, 8),
        createdAt: DateTime(2026, 12, 18, 8),
      ),
    ]);
  }

  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) async =>
      const Right(null);

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async =>
      const Left(ServerFailure());
}

class _FakeMealScheduleRepo implements MealScheduleRepository {
  List<MealSchedule> stored = MealSchedule.defaultSchedules();

  @override
  Future<Either<Failure, List<MealSchedule>>> getMealSchedules() async =>
      Right(stored);

  @override
  Future<Either<Failure, List<MealSchedule>>> saveMealSchedules(
    List<MealSchedule> schedules,
  ) async {
    stored = schedules;
    return Right(stored);
  }
}

class _FakeMealScheduleNotificationService
    implements MealScheduleNotificationService {
  List<MealSchedule>? synced;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> syncSchedules(List<MealSchedule> schedules) async {
    synced = schedules;
  }

  @override
  Future<void> cancelAll() async {}
}

class _FakeRecipeRepo implements RecipeRepository {
  final List<Recipe> recipes = [];

  @override
  Future<Either<Failure, List<Recipe>>> listRecipes() async => Right(recipes);

  @override
  Future<Either<Failure, Recipe>> createRecipe({
    required String name,
    required double servings,
    required List<RecipeIngredient> ingredients,
  }) async {
    final created = Recipe(
      id: 'rec-${recipes.length + 1}',
      name: name,
      servings: servings,
      ingredients: ingredients,
    );
    recipes.add(created);
    return Right(created);
  }

  @override
  Future<Either<Failure, void>> deleteRecipe(String recipeId) async =>
      const Right(null);

  @override
  Future<Either<Failure, MealLog>> logRecipe({
    required String recipeId,
    required MealType mealType,
    required double servingsEaten,
  }) async {
    return Right(
      MealLog(
        id: 'logged-rec',
        userId: 'u1',
        mealType: mealType,
        name: 'Receta',
        source: MealSource.manual,
        calories: 300,
        proteinG: 20,
        carbsG: 30,
        fatsG: 10,
        loggedAt: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    );
  }
}

class _FakeTimezoneProvider implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'America/Caracas';
}

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('SpeedDialFab expands and triggers all 4 quick actions', (
    tester,
  ) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          floatingActionButton: SpeedDialFab(
            actions: [
              SpeedDialAction(
                key: const ValueKey('speed_dial_action_meal'),
                label: 'Registrar comida',
                icon: Icons.restaurant_rounded,
                onTap: () => tapped.add('meal'),
              ),
              SpeedDialAction(
                key: const ValueKey('speed_dial_action_water'),
                label: 'Registrar agua',
                icon: Icons.water_drop_rounded,
                onTap: () => tapped.add('water'),
              ),
              SpeedDialAction(
                key: const ValueKey('speed_dial_action_weight'),
                label: 'Registrar peso',
                icon: Icons.monitor_weight_rounded,
                onTap: () => tapped.add('weight'),
              ),
              SpeedDialAction(
                key: const ValueKey('speed_dial_action_activity'),
                label: 'Registrar actividad',
                icon: Icons.directions_run_rounded,
                onTap: () => tapped.add('activity'),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Registrar comida'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('global_speed_dial_fab')));
    await tester.pumpAndSettle();

    expect(find.text('Registrar comida'), findsOneWidget);
    expect(find.text('Registrar agua'), findsOneWidget);
    expect(find.text('Registrar peso'), findsOneWidget);
    expect(find.text('Registrar actividad'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('speed_dial_action_meal')));
    await tester.pumpAndSettle();
    expect(tapped, ['meal']);
    expect(find.text('Registrar comida'), findsNothing);
  });

  testWidgets('Voice meal flow transcribes, edits, analyzes, and logs items', (
    tester,
  ) async {
    final nutritionRepo = _FakeNutritionRepo();
    final foodCatalogRepo = _FakeFoodCatalogRepo();
    final mealEntryBloc = MealEntryBloc(
      estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
      logMeal: LogMealUseCase(nutritionRepo),
    );

    await tester.pumpWidget(
      _wrap(
        BlocProvider<MealEntryBloc>.value(
          value: mealEntryBloc,
          child: MealLogBottomSheet(
            photoPicker: _FakePhotoPicker(),
            initialTab: 4, // Voz IA
            voiceInputService: _FakeVoiceInputService(),
            foodCatalogRepository: foodCatalogRepo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('voice_mic_button')));
    await tester.pumpAndSettle();
    expect(find.text('Una arepa con queso'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('voice_meal_text_field')),
      'Una arepa asada con queso',
    );
    await tester.tap(find.byKey(const ValueKey('voice_analyze_button')));
    await tester.pumpAndSettle();

    expect(foodCatalogRepo.lastParsedText, 'Una arepa asada con queso');
    expect(find.text('Arepa asada'), findsOneWidget);
    final saveBtn = find.byKey(const ValueKey('voice_save_meals_button'));
    expect(saveBtn, findsOneWidget);
    await tester.ensureVisible(saveBtn);
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();
    expect(nutritionRepo.loggedMeals.length, 1);
    expect(nutritionRepo.loggedMeals.first.calories, 260);
  });

  testWidgets('MealSchedulesBottomSheet toggles schedule and syncs notifications', (
    tester,
  ) async {
    final repo = _FakeMealScheduleRepo();
    final notif = _FakeMealScheduleNotificationService();
    final cubit = MealScheduleCubit(
      repository: repo,
      notificationService: notif,
    )..loadSchedules();

    await tester.pumpWidget(
      _wrap(
        BlocProvider<MealScheduleCubit>.value(
          value: cubit,
          child: const MealSchedulesBottomSheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Desayuno'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('meal_schedule_switch_0')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('save_meal_schedules_button')));
    await tester.pumpAndSettle();

    expect(repo.stored.first.enabled, isTrue);
    expect(notif.synced?.first.enabled, isTrue);
  });

  testWidgets('CreateRecipeBottomSheet computes per-serving macros in real time', (
    tester,
  ) async {
    final recipeRepo = _FakeRecipeRepo();
    final cubit = RecipesCubit(recipeRepo);

    await tester.pumpWidget(
      _wrap(
        BlocProvider<RecipesCubit>.value(
          value: cubit,
          child: const CreateRecipeBottomSheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('recipe_name_field')),
      'Bowl proteico',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recipe_servings_field')),
      '2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recipe_ing_name_field')),
      'Pollo',
    );
    await tester.enterText(
      find.byKey(const ValueKey('recipe_ing_kcal_field')),
      '400',
    );
    await tester.tap(find.byKey(const ValueKey('recipe_add_ingredient_btn')));
    await tester.pumpAndSettle();

    // 400 kcal / 2 servings = 200 kcal per serving
    expect(find.textContaining('200 kcal'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('save_recipe_button')));
    await tester.pumpAndSettle();
    expect(recipeRepo.recipes.length, 1);
    expect(recipeRepo.recipes.first.perServingMacros.kcal, 200);
  });

  testWidgets('CopyMealsBottomSheet previews source meals and clones to target date', (
    tester,
  ) async {
    final nutritionRepo = _FakeNutritionRepo();
    await tester.pumpWidget(
      _wrap(
        CopyMealsBottomSheet(
          nutritionRepository: nutritionRepo,
          timezoneProvider: _FakeTimezoneProvider(),
          targetDate: DateTime(2026, 12, 18),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Avena con fruta'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm_copy_meals_button')));
    await tester.pumpAndSettle();

    expect(nutritionRepo.lastCopySourceDate, '2026-12-17');
    expect(nutritionRepo.lastCopyTargetDate, '2026-12-18');
  });
}
