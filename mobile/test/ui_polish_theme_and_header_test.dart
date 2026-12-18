import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fitcore_mobile/core/router/dashboard_shell_page.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/theme/app_tokens.dart';
import 'package:fitcore_mobile/core/theme/theme_mode_cubit.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/health/presentation/widgets/health_connect_sync_card.dart';
import 'package:fitcore_mobile/features/health/presentation/bloc/health_sync_bloc.dart';
import 'package:fitcore_mobile/features/health/domain/services/health_connect_gateway.dart';
import 'package:fitcore_mobile/features/health/domain/repositories/health_metrics_repository.dart';
import 'package:fitcore_mobile/features/health/domain/entities/health_daily_metric.dart';
import 'package:fitcore_mobile/features/health/domain/usecases/sync_health_connect_usecase.dart';
import 'package:fitcore_mobile/features/nutrition/domain/entities/nutrition_entities.dart';
import 'package:fitcore_mobile/features/nutrition/domain/repositories/nutrition_repository.dart';
import 'package:fitcore_mobile/features/nutrition/domain/services/meal_photo_picker.dart';
import 'package:fitcore_mobile/features/nutrition/domain/usecases/nutrition_usecases.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/hydration_card.dart';
import 'package:fitcore_mobile/features/nutrition/presentation/widgets/meal_log_bottom_sheet.dart';
import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';

import 'auth_bloc_and_interceptor_test.dart';

class _InMemoryThemeStorage implements ThemeStorage {
  String? value;

  @override
  Future<String?> readThemeMode() async => value;

  @override
  Future<void> writeThemeMode(String v) async {
    value = v;
  }
}

void expectNoDarkSurfaceContainers(WidgetTester tester) {
  for (final container in tester.widgetList<Container>(
    find.byType(Container),
  )) {
    final dec = container.decoration;
    if (dec is BoxDecoration) {
      expect(dec.color, isNot(AppPalette.dark.surface));
      expect(dec.color, isNot(AppPalette.dark.surfaceElevated));
    }
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ThemeModeCubit & HydrationCard', () {
    test('persists and restores light, dark, and system theme modes', () async {
      final storage = _InMemoryThemeStorage();
      final cubit = ThemeModeCubit(storage: storage);
      expect(cubit.state, ThemeMode.dark);

      await cubit.setThemeMode(ThemeMode.light);
      expect(cubit.state, ThemeMode.light);
      expect(storage.value, 'light');

      final reloaded = ThemeModeCubit(storage: storage);
      await reloaded.load();
      expect(reloaded.state, ThemeMode.light);

      await reloaded.setThemeMode(ThemeMode.system);
      expect(reloaded.state, ThemeMode.system);
      expect(storage.value, 'system');

      await cubit.close();
      await reloaded.close();
    });

    testWidgets('HydrationCard shows Meta cumplida badge only when target met', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: HydrationCard(
              consumedMl: 1500,
              targetMl: 2500,
              isMutating: false,
              onQuickAdd: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Meta cumplida'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: HydrationCard(
              consumedMl: 2500,
              targetMl: 2500,
              isMutating: false,
              onQuickAdd: (_) {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Meta cumplida'), findsOneWidget);
    });
  });

  group('DashboardShellPage header, theme switcher & logout sheet', () {
    testWidgets(
      'renders dynamic Spanish greeting, initials avatar, theme toggle, and relocates logout to sheet',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final storage = _InMemoryThemeStorage();
        final themeCubit = ThemeModeCubit(storage: storage);
        final authRepo = FakeAuthRepository();
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
          signOut: SignOutUseCase(authRepo),
        );
        addTearDown(() async {
          await themeCubit.close();
          await authBloc.close();
        });

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ThemeModeCubit>.value(value: themeCubit),
              BlocProvider<AuthBloc>.value(value: authBloc),
            ],
            child: BlocBuilder<ThemeModeCubit, ThemeMode>(
              builder: (context, mode) {
                return MaterialApp(
                  themeMode: mode,
                  theme: AppTheme.light(),
                  darkTheme: AppTheme.dark(),
                  home: DashboardShellPage(
                    user: AuthUser(
                      id: 'u-1',
                      email: 'joseph@fitcore.dev',
                      fullName: 'Joseph Jimenez',
                      authProvider: 'google',
                      createdAt: DateTime.utc(2026, 12, 15),
                    ),
                    summary: sampleBiometricSummary(),
                    nowOverride: DateTime(2026, 12, 15, 9, 30),
                    weightLogBlocFactory: () =>
                        WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Dynamic morning greeting + formatted Spanish date + initials avatar.
        expect(find.text('Buenos días, Joseph'), findsOneWidget);
        expect(find.text('Martes, 15 dic'), findsOneWidget);
        expect(find.text('JJ'), findsOneWidget);

        // Logout button is NOT directly in the AppBar.
        expect(find.byTooltip('Cerrar sesión'), findsNothing);

        // Quick theme toggle switches from dark to light.
        await tester.tap(find.byTooltip('Cambiar apariencia'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(themeCubit.state, ThemeMode.light);

        // Tapping initials opens Perfil y apariencia sheet with theme selector and logout.
        await tester.tap(find.text('JJ'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Perfil y apariencia'), findsOneWidget);
        expect(find.text('Sistema'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(find.text('Claro'), findsOneWidget);

        // Tapping Cerrar sesión triggers signOut.
        final logoutBtn =
            find.byKey(const ValueKey<String>('profile_sheet_logout_button'));
        await tester.ensureVisible(logoutBtn);
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();
        expect(authRepo.signOutCalls, 1);
      },
    );

    testWidgets(
      'Light theme integral: DashboardShellPage, HydrationCard & HealthConnectSyncCard never use dark surface colors',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(375, 812));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authRepo = FakeAuthRepository();
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
          signOut: SignOutUseCase(authRepo),
        );
        final tz = _StubTz();
        final healthGateway = _StubHealthGateway();
        final healthRepo = _StubHealthRepo();
        HealthSyncBloc makeHealthBloc() => HealthSyncBloc(
              syncHealthConnect: SyncHealthConnectUseCase(
                gateway: healthGateway,
                repository: healthRepo,
                timezoneProvider: tz,
              ),
              getDailyMetric: GetDailyHealthMetricUseCase(
                repository: healthRepo,
                timezoneProvider: tz,
              ),
            );
        final cardHealthBloc = makeHealthBloc();
        addTearDown(() async {
          await authBloc.close();
          await cardHealthBloc.close();
        });

        await tester.pumpWidget(
          BlocProvider<AuthBloc>.value(
            value: authBloc,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: DashboardShellPage(
                user: AuthUser(
                  id: 'u-1',
                  email: 'joseph@fitcore.dev',
                  fullName: 'Joseph Jimenez',
                  authProvider: 'google',
                  createdAt: DateTime.utc(2026, 12, 15),
                ),
                summary: sampleBiometricSummary(),
                weightLogBlocFactory: () =>
                    WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                healthSyncBlocFactory: makeHealthBloc,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expectNoDarkSurfaceContainers(tester);

        // Verify HydrationCard and HealthConnectSyncCard in AppTheme.light()
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<HealthSyncBloc>.value(value: cardHealthBloc),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      HydrationCard(
                        consumedMl: 1200,
                        targetMl: 2500,
                        isMutating: false,
                        onQuickAdd: (_) {},
                      ),
                      const HealthConnectSyncCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expectNoDarkSurfaceContainers(tester);
      },
    );

    testWidgets(
      'System bar clearance (48dp bottom viewPadding): MealLogBottomSheet & profile sheet stay above reserved bar',
      (tester) async {
        const screenSize = Size(412, 915);
        await tester.binding.setSurfaceSize(screenSize);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final authRepo = FakeAuthRepository();
        final anthroRepo = FakeAnthropometryRepository()
          ..summaryResult = Right(sampleBiometricSummary());
        final authBloc = AuthBloc(
          restoreSession: RestoreSessionUseCase(authRepo),
          signInWithGoogle: SignInWithGoogleUseCase(authRepo),
          getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
          signOut: SignOutUseCase(authRepo),
        );
        final nutritionRepo = _StubNutritionRepo();
        final mealBloc = MealEntryBloc(
          logMeal: LogMealUseCase(nutritionRepo),
          estimateMealPhoto: EstimateMealPhotoUseCase(nutritionRepo),
        );
        addTearDown(() async {
          await authBloc.close();
          await mealBloc.close();
        });

        // 1. Verify MealLogBottomSheet AI Photo buttons clear the 48dp bottom bar
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: screenSize,
              viewPadding: EdgeInsets.only(bottom: 48),
              padding: EdgeInsets.only(bottom: 48),
            ),
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showModalBottomSheet<bool>(
                          context: ctx,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => BlocProvider<MealEntryBloc>.value(
                            value: mealBloc,
                            child: MealLogBottomSheet(
                              photoPicker: _StubPhotoPicker(),
                            ),
                          ),
                        );
                      },
                      child: const Text('OpenMeal'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('OpenMeal'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        await tester.tap(find.text('Foto IA'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final cameraRect = tester.getRect(find.text('Cámara'));
        final galleryRect = tester.getRect(find.text('Galería'));
        expect(cameraRect.bottom, lessThanOrEqualTo(screenSize.height - 48));
        expect(galleryRect.bottom, lessThanOrEqualTo(screenSize.height - 48));

        // 2. Verify profile & appearance sheet Cerrar sesión clears the 48dp bottom bar
        final themeCubit = ThemeModeCubit(storage: _InMemoryThemeStorage());
        addTearDown(themeCubit.close);

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: screenSize,
              viewPadding: EdgeInsets.only(bottom: 48),
              padding: EdgeInsets.only(bottom: 48),
            ),
            child: MultiBlocProvider(
              providers: [
                BlocProvider<ThemeModeCubit>.value(value: themeCubit),
                BlocProvider<AuthBloc>.value(value: authBloc),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                home: DashboardShellPage(
                  user: AuthUser(
                    id: 'u-1',
                    email: 'joseph@fitcore.dev',
                    fullName: 'Joseph Jimenez',
                    authProvider: 'google',
                    createdAt: DateTime.utc(2026, 12, 15),
                  ),
                  summary: sampleBiometricSummary(),
                  weightLogBlocFactory: () =>
                      WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('JJ'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final logoutRect = tester.getRect(
          find.byKey(const ValueKey<String>('profile_sheet_logout_button')),
        );
        expect(logoutRect.bottom, lessThanOrEqualTo(screenSize.height - 48));
      },
    );
  });
}

class _StubTz implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'UTC';
}

class _StubHealthGateway implements HealthConnectGateway {
  @override
  Future<HealthConnectReadResult> readDailyMetric(DateTime localDate) async =>
      const HealthConnectReadResult.unavailable();
}

class _StubHealthRepo implements HealthMetricsRepository {
  @override
  Future<Either<Failure, HealthDailyMetric?>> getDailyMetric(
    DateTime localDate, {
    required String timezone,
  }) async =>
      const Right(null);

  @override
  Future<Either<Failure, HealthDailyMetric>> upsertDailyMetric(
    HealthDailyMetric metric, {
    required String timezone,
  }) async =>
      const Left(ServerFailure());
}

class _StubPhotoPicker implements MealPhotoPicker {
  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async => null;
}

class _StubNutritionRepo implements NutritionRepository {
  @override
  Future<Either<Failure, void>> deleteMeal(String mealId) async =>
      const Right(null);

  @override
  Future<Either<Failure, MealEstimate>> estimateMealPhoto({
    required String filePath,
    String? hint,
  }) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, DailyIntakeSummary>> getDailyIntake({
    String? date,
    String? tz,
  }) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, MealLog>> logMeal(LogMealParams params) async =>
      const Left(ServerFailure());

  @override
  Future<Either<Failure, List<MealLog>>> copyMealsFromDate({
    required String sourceDate,
    required String targetDate,
    required int tzOffsetMinutes,
    MealType? mealType,
  }) async =>
      const Right([]);
}
