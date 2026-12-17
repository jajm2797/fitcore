import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:fitcore_mobile/core/error/failures.dart';
import 'package:fitcore_mobile/core/router/dashboard_shell_page.dart';
import 'package:fitcore_mobile/core/theme/app_theme.dart';
import 'package:fitcore_mobile/core/theme/app_tokens.dart';
import 'package:fitcore_mobile/core/theme/theme_mode_cubit.dart';
import 'package:fitcore_mobile/core/utils/timezone_provider.dart';
import 'package:fitcore_mobile/core/widgets/fitcore_widgets.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/biometrics_entities.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/entities/metabolic_preview_calculator.dart';
import 'package:fitcore_mobile/features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'package:fitcore_mobile/features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'package:fitcore_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:fitcore_mobile/features/auth/domain/usecases/auth_usecases.dart';
import 'package:fitcore_mobile/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitcore_mobile/features/health/domain/entities/health_daily_metric.dart';
import 'package:fitcore_mobile/features/health/domain/repositories/health_metrics_repository.dart';
import 'package:fitcore_mobile/features/health/domain/services/health_connect_gateway.dart';
import 'package:fitcore_mobile/features/health/domain/usecases/sync_health_connect_usecase.dart';
import 'package:fitcore_mobile/features/health/presentation/bloc/health_sync_bloc.dart';
import 'package:fitcore_mobile/features/health/presentation/widgets/health_connect_sync_card.dart';
import 'package:fitcore_mobile/features/hydration/domain/entities/water_reminder.dart';
import 'package:fitcore_mobile/features/hydration/domain/repositories/water_reminder_repository.dart';
import 'package:fitcore_mobile/features/hydration/domain/services/water_reminder_scheduler.dart';
import 'package:fitcore_mobile/features/hydration/domain/usecases/water_reminder_usecases.dart';
import 'package:fitcore_mobile/features/hydration/presentation/bloc/water_reminder_bloc.dart';
import 'package:fitcore_mobile/features/hydration/presentation/widgets/water_reminder_bottom_sheet.dart';

import 'auth_bloc_and_interceptor_test.dart';

class _InMemoryThemeStorage implements ThemeStorage {
  _InMemoryThemeStorage([this.value]);
  String? value;

  @override
  Future<String?> readThemeMode() async => value;

  @override
  Future<void> writeThemeMode(String mode) async {
    value = mode;
  }
}

class _FakeWaterReminderRepo implements WaterReminderRepository {
  WaterReminder current = const WaterReminder.defaults();

  @override
  Future<Either<Failure, WaterReminder>> getReminder() async => Right(current);

  @override
  Future<Either<Failure, WaterReminder>> upsertReminder(
    UpsertWaterReminderParams params,
  ) async {
    current = WaterReminder(
      userId: 'user-1',
      startMinute: params.startMinute,
      endMinute: params.endMinute,
      intervalMinutes: params.intervalMinutes,
      isEnabled: params.isEnabled,
      updatedAt: DateTime.utc(2026, 12, 16),
    );
    return Right(current);
  }
}

class _FakeWaterReminderScheduler implements WaterReminderScheduler {
  _FakeWaterReminderScheduler({required this.allowPermission});

  final bool allowPermission;
  int requestCount = 0;

  @override
  Future<bool> requestPermissions() async {
    requestCount += 1;
    return allowPermission;
  }

  @override
  Future<void> syncSchedule({
    required WaterReminder reminder,
    required int consumedMl,
    required int targetMl,
    DateTime? now,
  }) async {}

  @override
  Future<void> cancelTodayRemaining({DateTime? now}) async {}

  @override
  Future<void> cancelAll() async {}
}

class _FakeHealthGateway implements HealthConnectGateway {
  @override
  Future<HealthConnectReadResult> readDailyMetric(DateTime localDate) async {
    return const HealthConnectReadResult.unavailable();
  }
}

class _FakeHealthMetricsRepo implements HealthMetricsRepository {
  HealthDailyMetric? savedMetric;

  @override
  Future<Either<Failure, HealthDailyMetric?>> getDailyMetric(
    DateTime localDate, {
    required String timezone,
  }) async {
    return Right(savedMetric);
  }

  @override
  Future<Either<Failure, HealthDailyMetric>> upsertDailyMetric(
    HealthDailyMetric metric, {
    required String timezone,
  }) async {
    savedMetric = metric;
    return Right(metric);
  }
}

class _UtcTimezoneProvider implements TimezoneProvider {
  @override
  Future<String> getLocalTimezone() async => 'UTC';
}

BiometricSummary _buildSampleSummary({
  GoalType goalType = GoalType.loseFat,
  ActivityLevel activityLevel = ActivityLevel.moderate,
  double heightCm = 175,
  double weightKg = 76,
}) {
  final birthDate = DateTime(1995, 5, 10);
  final metrics = MetabolicPreviewCalculator.compute(
    birthDate: birthDate,
    sex: BiologicalSex.male,
    heightCm: heightCm,
    weightKg: weightKg,
    activityLevel: activityLevel,
    goalType: goalType,
    referenceDate: DateTime(2026, 12, 16),
  );
  return BiometricSummary(
    profile: BiometricProfile(
      id: 'prof-1',
      userId: 'user-1',
      birthDate: birthDate,
      biologicalSex: BiologicalSex.male,
      heightCm: heightCm,
      activityLevel: activityLevel,
      goalType: goalType,
      updatedAt: DateTime.utc(2026, 12, 16),
    ),
    latestWeight: WeightLogEntry(
      id: 'w-1',
      userId: 'user-1',
      weightKg: weightKg,
      recordedAt: DateTime.utc(2026, 12, 16),
    ),
    metrics: metrics,
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Profile & appearance sheet updates surface and text contrast reactively to Light mode',
    (tester) async {
      final testUser = AuthUser(
        id: 'user-1',
        email: 'joseph@fitcore.app',
        fullName: 'Joseph Jimenez',
        authProvider: 'google',
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final authRepo = FakeAuthRepository()..restoreResult = Right(testUser);
      final summary = _buildSampleSummary();
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(summary);
      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      final themeCubit = ThemeModeCubit(storage: _InMemoryThemeStorage('dark'));
      await themeCubit.load();
      addTearDown(themeCubit.close);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<ThemeModeCubit>.value(value: themeCubit),
          ],
          child: BlocBuilder<ThemeModeCubit, ThemeMode>(
            builder: (context, mode) {
              return MaterialApp(
                themeMode: mode,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                home: BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    if (state is! AuthAuthenticated) {
                      return const SizedBox.shrink();
                    }
                    return DashboardShellPage(
                      user: state.user,
                      summary: state.summary,
                      weightLogBlocFactory: () => WeightLogBloc(
                        logWeight: LogWeightUseCase(anthroRepo),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('profile_avatar_button')),
      );
      await tester.pumpAndSettle();

      // Initially dark surface
      var sheetMaterial = tester.widget<Material>(
        find.byKey(const ValueKey<String>('profile_appearance_sheet_surface')),
      );
      expect(sheetMaterial.color, AppPalette.dark.surface);

      // Switch to Light mode inside the sheet
      await tester.tap(find.text('Claro'));
      await tester.pumpAndSettle();

      sheetMaterial = tester.widget<Material>(
        find.byKey(const ValueKey<String>('profile_appearance_sheet_surface')),
      );
      expect(sheetMaterial.color, AppPalette.light.surface);

      final titleText = tester.widget<Text>(find.text('Perfil y apariencia'));
      expect(titleText.style?.color, AppPalette.light.textPrimary);
    },
  );

  testWidgets(
    'All four quick-action buttons share the same neutral resting state',
    (tester) async {
      final testUser = AuthUser(
        id: 'user-1',
        email: 'joseph@fitcore.app',
        fullName: 'Joseph Jimenez',
        authProvider: 'google',
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final authRepo = FakeAuthRepository()..restoreResult = Right(testUser);
      final summary = _buildSampleSummary();
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(summary);
      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: DashboardShellPage(
              user: testUser,
              summary: summary,
              weightLogBlocFactory: () =>
                  WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const labels = [
        'Registrar peso',
        'Registrar comida',
        'Registrar agua',
        'Registrar actividad',
      ];
      for (final label in labels) {
        final material = tester.widget<Material>(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          material.color,
          AppPalette.dark.surface,
          reason: '$label should use neutral surface color at rest',
        );
      }
    },
  );

  testWidgets(
    'WaterReminderBottomSheet requests permission on enable and shows Spanish banner when denied',
    (tester) async {
      final repo = _FakeWaterReminderRepo();
      final scheduler = _FakeWaterReminderScheduler(allowPermission: false);
      final bloc = WaterReminderBloc(
        getReminder: GetWaterReminderUseCase(repo),
        upsertReminder: UpsertWaterReminderUseCase(repo),
        scheduler: scheduler,
      )..add(const WaterReminderLoadRequested(consumedMl: 0, targetMl: 2000));
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: BlocProvider<WaterReminderBloc>.value(
              value: bloc,
              child: const WaterReminderBottomSheet(
                consumedMl: 0,
                targetMl: 2000,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Toggle reminders ON
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(scheduler.requestCount, 1);
      expect(
        find.byKey(
          const ValueKey<String>('water_reminder_permission_denied_banner'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Permiso de notificaciones denegado'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FitCoreUserAvatar renders photoUrl and falls back gracefully to initials',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: Column(
              children: [
                FitCoreUserAvatar(
                  fullName: 'Joseph Jimenez',
                  avatarUrl: null,
                ),
                FitCoreUserAvatar(
                  fullName: 'Joseph Jimenez',
                  avatarUrl: 'https://invalid.fitcore.test/avatar.png',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('JJ'), findsAtLeastNWidgets(1));
      expect(find.byType(Image), findsOneWidget);
    },
  );

  testWidgets(
    'HealthConnectSyncCard manual entry saves source_app=manual and notifies callback',
    (tester) async {
      final repo = _FakeHealthMetricsRepo();
      final tz = _UtcTimezoneProvider();
      final bloc = HealthSyncBloc(
        syncHealthConnect: SyncHealthConnectUseCase(
          gateway: _FakeHealthGateway(),
          repository: repo,
          timezoneProvider: tz,
        ),
        getDailyMetric: GetDailyHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
        saveManualMetric: SaveManualHealthMetricUseCase(
          repository: repo,
          timezoneProvider: tz,
        ),
      );
      addTearDown(bloc.close);
      var callbackFired = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: BlocProvider<HealthSyncBloc>.value(
              value: bloc,
              child: HealthConnectSyncCard(
                onMetricsSaved: () => callbackFired = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('health_manual_entry_button')),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('manual_health_steps')),
        '9200',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('manual_health_kcal')),
        '450',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('manual_health_hr')),
        '72',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('manual_health_sleep_hours')),
        '7',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('manual_health_sleep_mins')),
        '30',
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('manual_health_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(repo.savedMetric, isNotNull);
      expect(repo.savedMetric!.sourceApp, 'manual');
      expect(repo.savedMetric!.steps, 9200);
      expect(repo.savedMetric!.activeCalories, 450);
      expect(repo.savedMetric!.avgHeartRate, 72);
      expect(repo.savedMetric!.sleepMinutes, 450);
      expect(callbackFired, isTrue);
      expect(find.text('9200'), findsOneWidget);
    },
  );

  testWidgets(
    'Editing goals from profile sheet recalculates daily calories on Hoy',
    (tester) async {
      final testUser = AuthUser(
        id: 'user-1',
        email: 'joseph@fitcore.app',
        fullName: 'Joseph Jimenez',
        authProvider: 'google',
        createdAt: DateTime.utc(2026, 12, 1),
      );
      final authRepo = FakeAuthRepository()..restoreResult = Right(testUser);
      final initialSummary = _buildSampleSummary(goalType: GoalType.loseFat);
      final updatedSummary = _buildSampleSummary(goalType: GoalType.gainMuscle);
      final anthroRepo = FakeAnthropometryRepository()
        ..summaryResult = Right(initialSummary);
      final authBloc = AuthBloc(
        restoreSession: RestoreSessionUseCase(authRepo),
        signInWithGoogle: SignInWithGoogleUseCase(authRepo),
        signOut: SignOutUseCase(authRepo),
        getBiometricSummary: GetBiometricSummaryUseCase(anthroRepo),
      )..add(const AuthSessionChecked());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: BlocBuilder<AuthBloc, AuthState>(
              builder: (context, state) {
                if (state is! AuthAuthenticated) {
                  return const SizedBox.shrink();
                }
                return DashboardShellPage(
                  user: state.user,
                  summary: state.summary,
                  weightLogBlocFactory: () =>
                      WeightLogBloc(logWeight: LogWeightUseCase(anthroRepo)),
                  onUpdateProfileGoals: (params) async {
                    expect(params.goalType, GoalType.gainMuscle);
                    return Right(updatedSummary);
                  },
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify initial lose_fat target calories appear on Hoy
      expect(
        find.textContaining('${initialSummary.metrics.targetCalories} kcal'),
        findsAtLeastNWidgets(1),
      );

      // Open profile sheet and tap Editar metas y perfil
      await tester.tap(
        find.byKey(const ValueKey<String>('profile_avatar_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('profile_sheet_edit_goals_button')),
      );
      await tester.pumpAndSettle();

      // Switch goal to Ganar músculo and save
      await tester.tap(
        find.byKey(const ValueKey<String>('edit_goal_gain_muscle')),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('edit_profile_save_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('edit_profile_save_button')),
      );
      await tester.pumpAndSettle();

      // Verify Hoy now displays recalculated gain_muscle target calories
      expect(
        find.textContaining('${updatedSummary.metrics.targetCalories} kcal'),
        findsAtLeastNWidgets(1),
      );
      expect(find.text('Ganar músculo'), findsOneWidget);
    },
  );
}
