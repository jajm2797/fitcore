import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/network/cold_start_monitor.dart';
import 'package:fitcore_mobile/core/router/dashboard_shell_page.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/theme/theme_mode_cubit.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/core/widgets/guided_tour_overlay.dart';
import 'package:fitcore_mobile/features/analytics/domain/entities/analytics_entities.dart';
import 'package:fitcore_mobile/features/analytics/domain/repositories/analytics_repository.dart';
import 'package:fitcore_mobile/features/analytics/domain/usecases/get_progress_analytics_usecase.dart';
import 'package:fitcore_mobile/features/analytics/domain/usecases/get_weekly_adherence_usecase.dart';
import 'package:fitcore_mobile/features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/pages/metabolic_summary_page.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/food_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/parsed_food_item.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/food_catalog_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_photo_picker.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/food_catalog_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/barcode_scanner_sheet.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';

import 'auth_bloc_and_interceptor_test.dart';
import 'nutrition_bloc_test.dart';

class _FixedTimezoneProvider implements TimezoneProvider {
  const _FixedTimezoneProvider(this.tz);

  final String tz;

  @override
  Future<String> getLocalTimezone() async => tz;
}

class _Sprint9AnalyticsRepo implements AnalyticsRepository {
  _Sprint9AnalyticsRepo({this.streakDays = 4});

  final int streakDays;

  @override
  Future<Either<Failure, ProgressAnalytics>> getProgress({
    int days = 30,
    String? tz,
  }) async =>
      const Right(ProgressAnalytics.empty());

  @override
  Future<Either<Failure, WeeklyAdherenceReport>> getWeeklyAdherence({
    String? tz,
  }) async {
    return Right(
      WeeklyAdherenceReport(
        timezone: tz ?? 'UTC',
        startDate: '2026-12-10',
        endDate: '2026-12-16',
        calorieAdherencePct: 88,
        hydrationAdherencePct: 90,
        trainingSessionsCompleted: 4,
        trainingSessionsPlanned: 4,
        trainingAdherencePct: 100,
        streakDays: streakDays,
        wearableSummary: const WearableWeeklySummary.empty(),
        plateau: const PlateauAlert(
          triggered: true,
          status: 'plateau',
          weightDeltaKg: 0.05,
          recentAvgWeightKg: 75.0,
          priorAvgWeightKg: 74.95,
          calorieAdherencePct: 88,
          messageKey: 'plateau_detected',
        ),
      ),
    );
  }
}

class _Sprint9FoodRepo implements FoodCatalogRepository {
  @override
  Future<Either<Failure, List<ParsedFoodItem>>> parseMealText(
    String text,
  ) async =>
      const Right([]);
  Either<Failure, BarcodeFood> barcodeResult = const Right(
    BarcodeFood(
      barcode: '7591234567890',
      name: 'Harina Local',
      brand: 'Marca Local',
      kcalPer100g: 0,
      proteinGPer100g: 0,
      carbsGPer100g: 0,
      fatGPer100g: 0,
      incomplete: true,
    ),
  );

  Either<Failure, NutritionLabelOCR> ocrResult = const Right(
    NutritionLabelOCR(
      kcalPer100g: 360,
      proteinGPer100g: 8.0,
      carbsGPer100g: 76.0,
      fatGPer100g: 2.0,
      servingSize: '50 g',
      confidence: 'high',
    ),
  );

  List<FrequentFood> frequent = [
    FrequentFood(
      name: 'Avena proteica',
      mealType: MealType.breakfast,
      calories: 380,
      proteinG: 26,
      carbsG: 48,
      fatsG: 9,
      servingLabel: '80 g',
      lastGrams: 80,
      logCount: 6,
      lastLoggedAt: DateTime.utc(2026, 12, 16),
    ),
  ];

  @override
  Future<Either<Failure, BarcodeFood>> lookupFoodByBarcode(String code) async =>
      barcodeResult;

  @override
  Future<Either<Failure, NutritionLabelOCR>> extractNutritionLabel(
    String filePath,
  ) async =>
      ocrResult;

  @override
  Future<Either<Failure, List<FrequentFood>>> listFrequentFoods({
    int limit = 10,
  }) async =>
      Right(frequent);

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
}

class _FakePhotoPicker implements MealPhotoPicker {
  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async =>
      '/tmp/fake_label.jpg';
}

final AuthUser _sampleUser = AuthUser(
  id: 'u-1',
  email: 'ana@fitcore.app',
  fullName: 'Ana Pérez',
  authProvider: 'google',
  createdAt: DateTime.utc(2026, 12, 1),
);

BiometricSummary _sampleSummary({GoalType goalType = GoalType.loseFat}) {
  return BiometricSummary(
    profile: BiometricProfile(
      id: 'bio-1',
      userId: 'user-1',
      birthDate: DateTime.utc(1995, 5, 10),
      biologicalSex: BiologicalSex.male,
      heightCm: 175,
      activityLevel: ActivityLevel.moderate,
      goalType: goalType,
      updatedAt: DateTime.utc(2026, 12, 16),
    ),
    latestWeight: WeightLogEntry(
      id: 'w-1',
      userId: 'user-1',
      weightKg: 75.0,
      recordedAt: DateTime.utc(2026, 12, 16),
    ),
    metrics: const MetabolicMetrics(
      ageYears: 31,
      bmi: 24.5,
      bmiCategory: BmiCategory.normal,
      bmr: 1700,
      tdee: 2450,
      targetCalories: 2000,
      macros: MacroTargets(proteinGrams: 150, carbsGrams: 200, fatGrams: 67),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'CU-30 tutorial runs on first visit, persists, and replays from Perfil y apariencia',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final authRepo = FakeAuthRepository();
    final anthroRepo = FakeAnthropometryRepository();
    final authBloc = AuthBloc(
      restoreSession: RestoreSessionUseCase(authRepo),
      signInWithGoogle: SignInWithGoogleUseCase(authRepo),
      signOut: SignOutUseCase(authRepo),
      getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
    );
    addTearDown(authBloc.close);
    final analyticsRepo = _Sprint9AnalyticsRepo(streakDays: 5);

    await tester.pumpWidget(
      BlocProvider<ThemeModeCubit>(
        create: (_) => ThemeModeCubit(),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: DashboardShellPage(
              user: _sampleUser,
              summary: _sampleSummary(),
              weightLogBlocFactory: () =>
                  WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
              progressAnalyticsBlocFactory: () => ProgressAnalyticsBloc(
                getProgressAnalytics: GetProgressAnalyticsUseCase(
                  analyticsRepo,
                  const _FixedTimezoneProvider('UTC'),
                ),
                getWeeklyAdherence: GetWeeklyAdherenceUseCase(
                  analyticsRepo,
                  const _FixedTimezoneProvider('UTC'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));

    // First visit shows the tour overlay, updated step title, and daily streak chip.
    expect(find.byKey(const ValueKey<String>('guided_tour_overlay')), findsOneWidget);
    expect(find.text('Racha y anillos semanales'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('daily_streak_chip')), findsOneWidget);
    expect(find.text('Racha: 5 días'), findsOneWidget);

    // Advance to step 2 (Siguiente) and step back (Anterior).
    await tester.tap(find.byKey(const ValueKey<String>('tour_next_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Tu balance calórico'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('tour_prev_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Racha y anillos semanales'), findsOneWidget);

    // Dismiss the tour via Saltar.
    await tester.tap(find.byKey(const ValueKey<String>('tour_skip_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('guided_tour_overlay')), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('fitcore_hoy_tour_completed_v1'), isTrue);

    // Replay from Perfil y apariencia -> Ver tutorial.
    await tester.tap(find.byKey(const ValueKey<String>('profile_avatar_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('profile_sheet_tour_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey<String>('guided_tour_overlay')), findsOneWidget);
  });

  testWidgets(
      'GuidedTourOverlay scrolls off-screen Wearables target into view above bottom nav bar',
      (tester) async {
    final topKey = GlobalKey();
    final wearablesKey = GlobalKey();
    final navBarKey = GlobalKey();
    var finished = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => Stack(
            children: [
              Scaffold(
                bottomNavigationBar: NavigationBar(
                  key: navBarKey,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.today_rounded),
                      label: 'Hoy',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.insights_rounded),
                      label: 'Progreso',
                    ),
                  ],
                ),
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        key: topKey,
                        height: 120,
                        alignment: Alignment.center,
                        child: const Text('Inicio'),
                      ),
                      const SizedBox(height: 1100),
                      Container(
                        key: wearablesKey,
                        height: 100,
                        alignment: Alignment.center,
                        child: const Text('Wearables Card'),
                      ),
                      const SizedBox(height: 200),
                    ],
                  ),
                ),
              ),
              GuidedTourOverlay(
                steps: [
                  GuidedTourStep(
                    targetKey: topKey,
                    title: 'Inicio',
                    description: 'Paso inicial',
                    icon: Icons.home_rounded,
                  ),
                  GuidedTourStep(
                    targetKey: wearablesKey,
                    title: 'Reloj y anillo (Wearables)',
                    description: 'Conecta Health Connect',
                    icon: Icons.watch_rounded,
                  ),
                ],
                onFinish: () => finished = true,
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Inicio'), findsWidgets);

    // Move to off-screen Wearables step and let Scrollable.ensureVisible settle.
    await tester.tap(find.byKey(const ValueKey<String>('tour_next_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 450));

    final wearablesBox =
        wearablesKey.currentContext!.findRenderObject()! as RenderBox;
    final wearablesRect =
        wearablesBox.localToGlobal(Offset.zero) & wearablesBox.size;
    final navBarBox = navBarKey.currentContext!.findRenderObject()! as RenderBox;
    final navBarTop = navBarBox.localToGlobal(Offset.zero).dy;

    expect(wearablesRect.bottom, lessThanOrEqualTo(navBarTop));
    expect(finished, isFalse);
  });

  testWidgets(
      'Calorie deficit warning appears at target and advisory card never auto-applies',
      (tester) async {
    final anthroRepo = FakeAnthropometryRepository();
    var reviewTapped = false;
    var dismissed = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return MetabolicSummaryPage(
                user: _sampleUser,
                summary: _sampleSummary(goalType: GoalType.loseFat),
                weightLogBlocFactory: () =>
                    WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                consumedCalories: 2050,
                coldStartBanner: const ColdStartStatusBanner(visible: true),
                calorieAdvisory: dismissed
                    ? null
                    : const CalorieAdvisory(
                        shouldReview: true,
                        reason: 'plateau',
                        weeklyRateKg: 0.05,
                        suggestedDeltaKcal: -150,
                        messageKey: 'advisory_plateau',
                      ),
                onReviewAdvisory: () => reviewTapped = true,
                onDismissAdvisory: () => setState(() => dismissed = true),
              );
            },
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey<String>('cold_start_banner')), findsOneWidget);
    expect(find.text('Despertando el servidor, un momento...'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calorie_goal_explanation')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('deficit_limit_warning')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calorie_advisory_card')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('advisory_review_button')));
    expect(reviewTapped, isTrue);

    await tester.tap(find.byKey(const ValueKey<String>('advisory_keep_current_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey<String>('calorie_advisory_card')), findsNothing);
  });

  testWidgets('Incomplete barcode shows OCR CTA and opens editable label review',
      (tester) async {
    final foodRepo = _Sprint9FoodRepo();
    final cubit = BarcodeLookupCubit(
      lookupFoodByBarcode: LookupFoodByBarcodeUseCase(foodRepo),
      extractNutritionLabel: ExtractNutritionLabelUseCase(foodRepo),
    );
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: BlocProvider<BarcodeLookupCubit>.value(
            value: cubit,
            child: BarcodeScannerSheet(
              scannerPreviewOverride: const SizedBox.shrink(),
              photoPicker: _FakePhotoPicker(),
            ),
          ),
        ),
      ),
    );

    await cubit.lookupBarcode('7591234567890');
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('barcode_incomplete_banner')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('barcode_ocr_cta_button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('barcode_ocr_cta_button')));
    await tester.pumpAndSettle();

    expect(find.text('Revisar tabla nutricional'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('barcode_ocr_confirm_button')), findsOneWidget);
  });

  testWidgets('Frequent foods row prefills manual meal form on one tap',
      (tester) async {
    final foodRepo = _Sprint9FoodRepo();
    final nutritionRepo = FakeNutritionRepository();
    final catalogBloc = FoodCatalogBloc(
      searchFoods: SearchFoodsUseCase(foodRepo),
      createFood: CreateFoodUseCase(foodRepo),
      listFavorites: ListFavoriteMealsUseCase(foodRepo),
      createFavorite: CreateFavoriteMealUseCase(foodRepo),
      deleteFavorite: DeleteFavoriteMealUseCase(foodRepo),
      listFrequentFoods: ListFrequentFoodsUseCase(foodRepo),
    )..add(const FoodCatalogOpened());
    addTearDown(catalogBloc.close);

    final mealEntryBloc = MealEntryBloc(
      estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
      logMeal: LogMealUseCase(nutritionRepo),
    );
    addTearDown(mealEntryBloc.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MultiBlocProvider(
            providers: [
              BlocProvider<FoodCatalogBloc>.value(value: catalogBloc),
              BlocProvider<MealEntryBloc>.value(value: mealEntryBloc),
            ],
            child: MealLogBottomSheet(photoPicker: _FakePhotoPicker()),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('frequent_foods_row')), findsOneWidget);
    await tester.tap(find.text('Avena proteica (380 kcal · 80 g)'));
    await tester.pumpAndSettle();

    expect(find.text('Avena proteica'), findsWidgets);
    expect(find.text('380'), findsOneWidget);
  });
}
