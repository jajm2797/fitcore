import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/config/injection_container.dart';
import 'core/router/session_gate_page.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_tokens.dart';
import 'core/theme/theme_mode_cubit.dart';
import 'core/utils/timezone_provider.dart';
import 'features/activities/presentation/bloc/daily_activities_bloc.dart';
import 'features/analytics/domain/services/progress_photo_local_store.dart';
import 'features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import 'features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import 'features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import 'features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import 'features/anthropometry/presentation/widgets/edit_profile_goals_sheet.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/health/presentation/bloc/health_sync_bloc.dart';
import 'features/hydration/presentation/bloc/water_reminder_bloc.dart';
import 'features/nutrition/domain/repositories/food_catalog_repository.dart';
import 'features/nutrition/domain/repositories/nutrition_repository.dart';
import 'features/nutrition/domain/services/meal_photo_picker.dart';
import 'features/nutrition/domain/services/voice_input_service.dart';
import 'features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import 'features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import 'features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import 'features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import 'features/nutrition/presentation/bloc/meal_schedule_cubit.dart';
import 'features/nutrition/presentation/bloc/recipes_cubit.dart';
import 'features/training/domain/services/rest_timer_notification_service.dart';
import 'features/training/presentation/bloc/training_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppPalette.dark.canvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  await initDependencies();
  final themeModeCubit = sl<ThemeModeCubit>();
  await themeModeCubit.load();
  runApp(
    FitCoreApp(
      authBloc: sl<AuthBloc>()..add(const AuthSessionChecked()),
      themeModeCubit: themeModeCubit,
      onboardingBlocFactory: () => sl<OnboardingBloc>(),
      weightLogBlocFactory: () => sl<WeightLogBloc>(),
      dailyIntakeBlocFactory: () => sl<DailyIntakeBloc>(),
      mealEntryBlocFactory: () => sl<MealEntryBloc>(),
      mealPhotoPicker: sl<MealPhotoPicker>(),
      foodCatalogBlocFactory: () => sl<FoodCatalogBloc>(),
      barcodeLookupCubitFactory: () => sl<BarcodeLookupCubit>(),
      waterReminderBlocFactory: () => sl<WaterReminderBloc>(),
      dailyActivitiesBlocFactory: () => sl<DailyActivitiesBloc>(),
      progressAnalyticsBlocFactory: () => sl<ProgressAnalyticsBloc>(),
      trainingBlocFactory: () => sl<TrainingBloc>(),
      healthSyncBlocFactory: () => sl<HealthSyncBloc>(),
      photoLocalStore: sl<ProgressPhotoLocalStore>(),
      restTimerNotificationService: sl<RestTimerNotificationService>(),
      voiceInputService: sl<VoiceInputService>(),
      foodCatalogRepository: sl<FoodCatalogRepository>(),
      nutritionRepository: sl<NutritionRepository>(),
      timezoneProvider: sl<TimezoneProvider>(),
      mealScheduleCubitFactory: () => sl<MealScheduleCubit>(),
      recipesCubitFactory: () => sl<RecipesCubit>(),
      onUpdateProfileGoals: sl<UpsertBiometricProfileUseCase>().call,
    ),
  );
}

/// Root FitCore Flutter application widget.
class FitCoreApp extends StatelessWidget {
  const FitCoreApp({
    super.key,
    required this.authBloc,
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
    this.themeModeCubit,
    this.onUpdateProfileGoals,
  });

  final AuthBloc authBloc;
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
  final ThemeModeCubit? themeModeCubit;
  final UpdateProfileGoalsCallback? onUpdateProfileGoals;

  @override
  Widget build(BuildContext context) {
    final cubit = themeModeCubit ?? ThemeModeCubit();
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        if (themeModeCubit != null)
          BlocProvider<ThemeModeCubit>.value(value: cubit)
        else
          BlocProvider<ThemeModeCubit>(create: (_) => cubit),
      ],
      child: BlocBuilder<ThemeModeCubit, ThemeMode>(
        builder: (context, themeMode) {
          final isDark = themeMode == ThemeMode.dark ||
              (themeMode == ThemeMode.system &&
                  platformBrightness == Brightness.dark);
          final activePalette = isDark ? AppPalette.dark : AppPalette.light;
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: activePalette.canvas,
              systemNavigationBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
            ),
          );
          return MaterialApp(
            title: 'FitCore',
            debugShowCheckedModeBanner: false,
            themeMode: themeMode,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeAnimationDuration: AppMotion.resolve(context, AppMotion.medium),
            home: SessionGatePage(
          onboardingBlocFactory: onboardingBlocFactory,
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
          );
        },
      ),
    );
  }
}
