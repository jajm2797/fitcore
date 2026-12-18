import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/activities/presentation/bloc/daily_activities_bloc.dart';
import '../../features/analytics/domain/services/progress_photo_local_store.dart';
import '../../features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import '../../features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import '../../features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import '../../features/anthropometry/presentation/pages/biometric_onboarding_page.dart';
import '../../features/anthropometry/presentation/widgets/edit_profile_goals_sheet.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/health/presentation/bloc/health_sync_bloc.dart';
import '../../features/hydration/presentation/bloc/water_reminder_bloc.dart';
import '../../features/nutrition/domain/repositories/food_catalog_repository.dart';
import '../../features/nutrition/domain/repositories/nutrition_repository.dart';
import '../../features/nutrition/domain/services/meal_photo_picker.dart';
import '../../features/nutrition/domain/services/voice_input_service.dart';
import '../../features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import '../../features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import '../../features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_schedule_cubit.dart';
import '../../features/nutrition/presentation/bloc/recipes_cubit.dart';
import '../../features/training/domain/services/rest_timer_notification_service.dart';
import '../../features/training/presentation/bloc/training_bloc.dart';
import '../theme/app_tokens.dart';
import '../utils/timezone_provider.dart';
import '../widgets/fitcore_widgets.dart';
import 'dashboard_shell_page.dart';

/// Top-level reactive session gate routing between Splash, Login, Onboarding, and Metabolic Summary.
class SessionGatePage extends StatelessWidget {
  const SessionGatePage({
    super.key,
    required this.onboardingBlocFactory,
    required this.weightLogBlocFactory,
    this.dailyIntakeBlocFactory,
    this.mealEntryBlocFactory,
    this.mealPhotoPicker,
    this.foodCatalogBlocFactory,
    this.barcodeLookupCubitFactory,
    this.waterReminderBlocFactory,
    this.dailyActivitiesBlocFactory,
    this.progressAnalyticsBlocFactory,
    this.trainingBlocFactory,
    this.healthSyncBlocFactory,
    this.photoLocalStore,
    this.restTimerNotificationService,
    this.voiceInputService,
    this.foodCatalogRepository,
    this.nutritionRepository,
    this.timezoneProvider,
    this.mealScheduleCubitFactory,
    this.recipesCubitFactory,
    this.onUpdateProfileGoals,
  });

  final OnboardingBloc Function() onboardingBlocFactory;
  final WeightLogBloc Function() weightLogBlocFactory;
  final DailyIntakeBloc Function()? dailyIntakeBlocFactory;
  final MealEntryBloc Function()? mealEntryBlocFactory;
  final MealPhotoPicker? mealPhotoPicker;
  final FoodCatalogBloc Function()? foodCatalogBlocFactory;
  final BarcodeLookupCubit Function()? barcodeLookupCubitFactory;
  final WaterReminderBloc Function()? waterReminderBlocFactory;
  final DailyActivitiesBloc Function()? dailyActivitiesBlocFactory;
  final ProgressAnalyticsBloc Function()? progressAnalyticsBlocFactory;
  final TrainingBloc Function()? trainingBlocFactory;
  final HealthSyncBloc Function()? healthSyncBlocFactory;
  final ProgressPhotoLocalStore? photoLocalStore;
  final RestTimerNotificationService? restTimerNotificationService;
  final VoiceInputService? voiceInputService;
  final FoodCatalogRepository? foodCatalogRepository;
  final NutritionRepository? nutritionRepository;
  final TimezoneProvider? timezoneProvider;
  final MealScheduleCubit Function()? mealScheduleCubitFactory;
  final RecipesCubit Function()? recipesCubitFactory;
  final UpdateProfileGoalsCallback? onUpdateProfileGoals;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final transitionDuration = AppMotion.resolve(context, AppMotion.medium);

        final Widget screen = switch (state) {
          AuthCheckingSession() => const _SplashView(
              key: ValueKey<String>('splash'),
            ),
          AuthUnauthenticated(:final errorMessage) => LoginPage(
              key: const ValueKey<String>('login'),
              isSigningIn: false,
              errorMessage: errorMessage,
            ),
          AuthSigningIn() => const LoginPage(
              key: ValueKey<String>('login'),
              isSigningIn: true,
            ),
          AuthNeedsOnboarding(:final user) => BlocProvider<OnboardingBloc>(
              key: ValueKey<String>('onboarding_${user.id}'),
              create: (_) => onboardingBlocFactory(),
              child: BiometricOnboardingPage(
                userFullName: user.fullName,
                onCompleted: (summary) {
                  context
                      .read<AuthBloc>()
                      .add(AuthOnboardingCompleted(summary));
                },
                onSignOut: () {
                  context.read<AuthBloc>().add(const AuthSignOutRequested());
                },
              ),
            ),
          AuthAuthenticated(:final user, :final summary, :final isRefreshing) =>
            DashboardShellPage(
              key: ValueKey<String>('summary_${user.id}'),
              user: user,
              summary: summary,
              isRefreshing: isRefreshing,
              weightLogBlocFactory: weightLogBlocFactory,
              dailyIntakeBlocFactory: dailyIntakeBlocFactory,
              mealEntryBlocFactory: mealEntryBlocFactory,
              mealPhotoPicker: mealPhotoPicker,
              foodCatalogBlocFactory: foodCatalogBlocFactory,
              barcodeLookupCubitFactory: barcodeLookupCubitFactory,
              waterReminderBlocFactory: waterReminderBlocFactory,
              dailyActivitiesBlocFactory: dailyActivitiesBlocFactory,
              progressAnalyticsBlocFactory: progressAnalyticsBlocFactory,
              trainingBlocFactory: trainingBlocFactory,
              healthSyncBlocFactory: healthSyncBlocFactory,
              photoLocalStore: photoLocalStore,
              restTimerNotificationService: restTimerNotificationService,
              voiceInputService: voiceInputService,
              foodCatalogRepository: foodCatalogRepository,
              nutritionRepository: nutritionRepository,
              timezoneProvider: timezoneProvider,
              mealScheduleCubitFactory: mealScheduleCubitFactory,
              recipesCubitFactory: recipesCubitFactory,
              onUpdateProfileGoals: onUpdateProfileGoals,
            ),
          AuthSummaryError(:final message) => _SummaryErrorView(
              key: const ValueKey<String>('summary_error'),
              message: message,
            ),
        };

        return AnimatedSwitcher(
          duration: transitionDuration,
          switchInCurve: AppMotion.standardCurve,
          child: screen,
        );
      },
    );
  }
}

class _SplashView extends StatefulWidget {
  const _SplashView({super.key});

  @override
  State<_SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<_SplashView> {
  Timer? _coldStartTimer;
  bool _isSlowStart = false;

  @override
  void initState() {
    super.initState();
    _coldStartTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _isSlowStart = true);
      }
    });
  }

  @override
  void dispose() {
    _coldStartTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return TelemetryScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  border: Border.all(color: palette.borderStrong, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.card - 1.5),
                  child: Image.asset(
                    'assets/branding/app_icon.png',
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    semanticLabel: 'Logo de FitCore',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: palette.accent,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                _isSlowStart
                    ? 'Despertando el servidor, un momento...'
                    : 'Preparando tu sesión...',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryErrorView extends StatelessWidget {
  const _SummaryErrorView({
    super.key,
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TelemetryScaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No pudimos cargar tu perfil metabólico',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                InlineErrorBanner(message: message),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: () {
                    context
                        .read<AuthBloc>()
                        .add(const AuthSummaryRefreshRequested());
                  },
                  child: const Text('Reintentar'),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      context
                          .read<AuthBloc>()
                          .add(const AuthSignOutRequested());
                    },
                    child: const Text('Cerrar sesión'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
