import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';

import '../../features/activities/data/datasources/activities_remote_datasource.dart';
import '../../features/activities/data/repositories/activities_repository_impl.dart';
import '../../features/activities/domain/repositories/activities_repository.dart';
import '../../features/activities/domain/usecases/activities_usecases.dart';
import '../../features/activities/presentation/bloc/daily_activities_bloc.dart';
import '../../features/analytics/data/datasources/analytics_extras_remote_datasource.dart';
import '../../features/analytics/data/datasources/analytics_remote_datasource.dart';
import '../../features/analytics/data/repositories/analytics_extras_repository_impl.dart';
import '../../features/analytics/data/repositories/analytics_repository_impl.dart';
import '../../features/analytics/data/services/local_progress_photo_store.dart';
import '../../features/analytics/domain/repositories/analytics_extras_repository.dart';
import '../../features/analytics/domain/repositories/analytics_repository.dart';
import '../../features/analytics/domain/services/progress_photo_local_store.dart';
import '../../features/analytics/domain/usecases/get_progress_analytics_usecase.dart';
import '../../features/analytics/domain/usecases/get_weekly_adherence_usecase.dart';
import '../../features/analytics/domain/usecases/sprint10_analytics_usecases.dart';
import '../../features/analytics/presentation/bloc/progress_analytics_bloc.dart';
import '../../features/anthropometry/data/datasources/anthropometry_remote_datasource.dart';
import '../../features/anthropometry/data/repositories/anthropometry_repository_impl.dart';
import '../../features/anthropometry/domain/repositories/anthropometry_repository.dart';
import '../../features/anthropometry/domain/usecases/anthropometry_usecases.dart';
import '../../features/anthropometry/presentation/bloc/onboarding_bloc.dart';
import '../../features/anthropometry/presentation/bloc/weight_log_bloc.dart';
import '../../features/auth/data/datasources/auth_remote_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/health/data/datasources/health_metrics_remote_datasource.dart';
import '../../features/health/data/repositories/health_metrics_repository_impl.dart';
import '../../features/health/data/services/health_connect_gateway_impl.dart';
import '../../features/health/domain/repositories/health_metrics_repository.dart';
import '../../features/health/domain/services/health_connect_gateway.dart';
import '../../features/health/domain/usecases/sync_health_connect_usecase.dart';
import '../../features/health/presentation/bloc/health_sync_bloc.dart';
import '../../features/hydration/data/datasources/hydration_remote_datasource.dart';
import '../../features/hydration/data/datasources/water_reminder_remote_datasource.dart';
import '../../features/hydration/data/repositories/hydration_repository_impl.dart';
import '../../features/hydration/data/repositories/water_reminder_repository_impl.dart';
import '../../features/hydration/data/services/local_water_reminder_scheduler.dart';
import '../../features/hydration/domain/repositories/hydration_repository.dart';
import '../../features/hydration/domain/repositories/water_reminder_repository.dart';
import '../../features/hydration/domain/services/water_reminder_scheduler.dart';
import '../../features/hydration/domain/usecases/log_water_usecase.dart';
import '../../features/hydration/domain/usecases/water_reminder_usecases.dart';
import '../../features/hydration/presentation/bloc/water_reminder_bloc.dart';
import '../../features/nutrition/data/datasources/food_catalog_remote_datasource.dart';
import '../../features/nutrition/data/datasources/meal_photo_picker.dart';
import '../../features/nutrition/data/datasources/nutrition_remote_datasource.dart';
import '../../features/nutrition/data/datasources/sprint11_nutrition_remote_datasource.dart';
import '../../features/nutrition/data/repositories/food_catalog_repository_impl.dart';
import '../../features/nutrition/data/repositories/meal_schedule_repository_impl.dart';
import '../../features/nutrition/data/repositories/nutrition_repository_impl.dart';
import '../../features/nutrition/data/repositories/recipe_repository_impl.dart';
import '../../features/nutrition/data/services/local_meal_schedule_notification_service.dart';
import '../../features/nutrition/data/services/speech_to_text_voice_input_service.dart';
import '../../features/nutrition/domain/repositories/food_catalog_repository.dart';
import '../../features/nutrition/domain/repositories/meal_schedule_repository.dart';
import '../../features/nutrition/domain/repositories/nutrition_repository.dart';
import '../../features/nutrition/domain/repositories/recipe_repository.dart';
import '../../features/nutrition/domain/services/meal_photo_picker.dart';
import '../../features/nutrition/domain/services/meal_schedule_notification_service.dart';
import '../../features/nutrition/domain/services/voice_input_service.dart';
import '../../features/nutrition/domain/usecases/food_catalog_usecases.dart';
import '../../features/nutrition/domain/usecases/nutrition_usecases.dart';
import '../../features/nutrition/presentation/bloc/barcode_lookup_cubit.dart';
import '../../features/nutrition/presentation/bloc/daily_intake_bloc.dart';
import '../../features/nutrition/presentation/bloc/food_catalog_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_entry_bloc.dart';
import '../../features/nutrition/presentation/bloc/meal_schedule_cubit.dart';
import '../../features/nutrition/presentation/bloc/recipes_cubit.dart';
import '../../features/training/data/datasources/training_remote_datasource.dart';
import '../../features/training/data/repositories/training_repository_impl.dart';
import '../../features/training/data/services/local_rest_timer_notification_service.dart';
import '../../features/training/domain/repositories/training_repository.dart';
import '../../features/training/domain/services/rest_timer_notification_service.dart';
import '../../features/training/domain/usecases/training_usecases.dart';
import '../../features/training/presentation/bloc/training_bloc.dart';
import '../network/auth_interceptor.dart';
import '../network/cold_start_monitor.dart';
import '../network/token_storage.dart';
import '../theme/theme_mode_cubit.dart';
import '../utils/timezone_provider.dart';
import 'app_config.dart';

/// Global service locator instance.
final GetIt sl = GetIt.instance;

/// Registers core networking, storage, repositories, use cases, and BLoCs.
Future<void> initDependencies({AppConfig config = const AppConfig()}) async {
  if (sl.isRegistered<AppConfig>()) {
    await sl.reset();
  }

  sl.registerSingleton<AppConfig>(config);
  sl.registerLazySingleton<ThemeModeCubit>(() => ThemeModeCubit());
  sl.registerLazySingleton<FlutterSecureStorage>(
    () => const FlutterSecureStorage(),
  );
  sl.registerLazySingleton<TokenStorage>(
    () => SecureTokenStorage(sl<FlutterSecureStorage>()),
  );
  sl.registerLazySingleton<TimezoneProvider>(
    () => MethodChannelTimezoneProvider(),
  );

  final timeout = config.effectiveTimeout;

  BaseOptions buildBaseOptions() => BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: timeout,
        receiveTimeout: timeout,
        sendTimeout: const Duration(seconds: 20),
        headers: const <String, dynamic>{
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

  // Dedicated un-intercepted client used exclusively for /auth/refresh calls.
  final refreshDio = Dio(buildBaseOptions());
  final apiDio = Dio(buildBaseOptions());
  final coldStartMonitor = ColdStartMonitor();
  sl.registerSingleton<ColdStartMonitor>(coldStartMonitor);

  apiDio.interceptors.add(coldStartMonitor.interceptor);
  apiDio.interceptors.add(
    AuthInterceptor(
      tokenStorage: sl<TokenStorage>(),
      refreshClient: refreshDio,
      retryClient: apiDio,
      onSessionExpired: () {
        if (sl.isRegistered<AuthBloc>()) {
          sl<AuthBloc>().add(const AuthSessionExpired());
        }
      },
    ),
  );

  sl.registerSingleton<Dio>(apiDio);

  // Auth feature
  sl.registerLazySingleton<GoogleIdTokenProvider>(
    () => NativeGoogleIdTokenProvider(
      serverClientId: config.googleServerClientId,
    ),
  );
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () => DioAuthRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      googleProvider: sl<GoogleIdTokenProvider>(),
      remoteDataSource: sl<AuthRemoteDataSource>(),
      tokenStorage: sl<TokenStorage>(),
    ),
  );
  sl.registerLazySingleton(() => SignInWithGoogleUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => RestoreSessionUseCase(sl<AuthRepository>()));
  sl.registerLazySingleton(() => SignOutUseCase(sl<AuthRepository>()));

  // Anthropometry feature
  sl.registerLazySingleton<AnthropometryRemoteDataSource>(
    () => DioAnthropometryRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AnthropometryRepository>(
    () => AnthropometryRepositoryImpl(sl<AnthropometryRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => GetBiometricSummaryUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => UpsertBiometricProfileUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => LogWeightUseCase(sl<AnthropometryRepository>()),
  );
  sl.registerLazySingleton(
    () => GetWeightHistoryUseCase(sl<AnthropometryRepository>()),
  );

  // Hydration feature
  sl.registerLazySingleton<HydrationRemoteDataSource>(
    () => DioHydrationRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<HydrationRepository>(
    () => HydrationRepositoryImpl(sl<HydrationRemoteDataSource>()),
  );
  sl.registerLazySingleton(() => LogWaterUseCase(sl<HydrationRepository>()));
  sl.registerLazySingleton<WaterReminderRemoteDataSource>(
    () => DioWaterReminderRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<WaterReminderRepository>(
    () => WaterReminderRepositoryImpl(sl<WaterReminderRemoteDataSource>()),
  );
  sl.registerLazySingleton<WaterReminderScheduler>(
    () => LocalWaterReminderScheduler(
      timezoneProvider: sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(
    () => GetWaterReminderUseCase(sl<WaterReminderRepository>()),
  );
  sl.registerLazySingleton(
    () => UpsertWaterReminderUseCase(sl<WaterReminderRepository>()),
  );

  // Nutrition feature
  sl.registerLazySingleton<MealPhotoPicker>(() => ImagePickerMealPhotoPicker());
  sl.registerLazySingleton<VoiceInputService>(
    () => SpeechToTextVoiceInputService(),
  );
  sl.registerLazySingleton<MealScheduleNotificationService>(
    () => LocalMealScheduleNotificationService(
      timezoneProvider: sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton<Sprint11NutritionRemoteDataSource>(
    () => DioSprint11NutritionRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<MealScheduleRepository>(
    () => MealScheduleRepositoryImpl(sl<Sprint11NutritionRemoteDataSource>()),
  );
  sl.registerLazySingleton<RecipeRepository>(
    () => RecipeRepositoryImpl(sl<Sprint11NutritionRemoteDataSource>()),
  );
  sl.registerLazySingleton<NutritionRemoteDataSource>(
    () => DioNutritionRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<NutritionRepository>(
    () => NutritionRepositoryImpl(sl<NutritionRemoteDataSource>()),
  );
  sl.registerLazySingleton<FoodCatalogRemoteDataSource>(
    () => DioFoodCatalogRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<FoodCatalogRepository>(
    () => FoodCatalogRepositoryImpl(sl<FoodCatalogRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => SearchFoodsUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => CreateFoodUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => ListFavoriteMealsUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => CreateFavoriteMealUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => DeleteFavoriteMealUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => LookupFoodByBarcodeUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => ListFrequentFoodsUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => ExtractNutritionLabelUseCase(sl<FoodCatalogRepository>()),
  );
  sl.registerLazySingleton(
    () => GetDailyIntakeUseCase(
      sl<NutritionRepository>(),
      sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(() => LogMealUseCase(sl<NutritionRepository>()));
  sl.registerLazySingleton(() => DeleteMealUseCase(sl<NutritionRepository>()));
  sl.registerLazySingleton(
    () => EstimateMealPhotoUseCase(sl<NutritionRepository>()),
  );

  // Activities feature
  sl.registerLazySingleton<ActivitiesRemoteDataSource>(
    () => DioActivitiesRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<ActivitiesRepository>(
    () => ActivitiesRepositoryImpl(sl<ActivitiesRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => GetDailyActivitiesUseCase(
      sl<ActivitiesRepository>(),
      sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(
    () => LogActivityUseCase(sl<ActivitiesRepository>()),
  );
  sl.registerLazySingleton(
    () => DeleteActivityUseCase(sl<ActivitiesRepository>()),
  );

  // Analytics feature
  sl.registerLazySingleton<AnalyticsRemoteDataSource>(
    () => DioAnalyticsRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AnalyticsRepository>(
    () => AnalyticsRepositoryImpl(sl<AnalyticsRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => GetProgressAnalyticsUseCase(
      sl<AnalyticsRepository>(),
      sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(
    () => GetWeeklyAdherenceUseCase(
      sl<AnalyticsRepository>(),
      sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton<AnalyticsExtrasRemoteDataSource>(
    () => DioAnalyticsExtrasRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<AnalyticsExtrasRepository>(
    () => AnalyticsExtrasRepositoryImpl(sl<AnalyticsExtrasRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => GetCalendarUseCase(sl<AnalyticsExtrasRepository>()),
  );
  sl.registerLazySingleton(
    () => GetMilestonesUseCase(sl<AnalyticsExtrasRepository>()),
  );
  sl.registerLazySingleton(
    () => ListProgressPhotosUseCase(sl<AnalyticsExtrasRepository>()),
  );
  sl.registerLazySingleton(
    () => CreateProgressPhotoUseCase(sl<AnalyticsExtrasRepository>()),
  );
  sl.registerLazySingleton(
    () => DeleteProgressPhotoUseCase(sl<AnalyticsExtrasRepository>()),
  );
  sl.registerLazySingleton<ProgressPhotoLocalStore>(
    () => DeviceProgressPhotoLocalStore(),
  );
  sl.registerLazySingleton<RestTimerNotificationService>(
    () => LocalRestTimerNotificationService(),
  );

  // Health Connect feature
  sl.registerLazySingleton<HealthConnectGateway>(
    () => HealthConnectGatewayImpl(),
  );
  sl.registerLazySingleton<HealthMetricsRemoteDataSource>(
    () => DioHealthMetricsRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<HealthMetricsRepository>(
    () => HealthMetricsRepositoryImpl(sl<HealthMetricsRemoteDataSource>()),
  );
  sl.registerLazySingleton(
    () => SyncHealthConnectUseCase(
      gateway: sl<HealthConnectGateway>(),
      repository: sl<HealthMetricsRepository>(),
      timezoneProvider: sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(
    () => GetDailyHealthMetricUseCase(
      repository: sl<HealthMetricsRepository>(),
      timezoneProvider: sl<TimezoneProvider>(),
    ),
  );
  sl.registerLazySingleton(
    () => SaveManualHealthMetricUseCase(
      repository: sl<HealthMetricsRepository>(),
      timezoneProvider: sl<TimezoneProvider>(),
    ),
  );

  // Training feature
  sl.registerLazySingleton<TrainingRemoteDataSource>(
    () => DioTrainingRemoteDataSource(sl<Dio>()),
  );
  sl.registerLazySingleton<TrainingRepository>(
    () => TrainingRepositoryImpl(sl<TrainingRemoteDataSource>()),
  );
  sl.registerLazySingleton(() => SearchExercisesUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => CreateExerciseUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => ListWeeklyRoutinesUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => UpsertRoutineDayUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => StartWorkoutSessionUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => LogWorkoutSetUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => FinishWorkoutSessionUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => GetExerciseHistoryUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(() => LogSpinningUseCase(sl<TrainingRepository>()));
  sl.registerLazySingleton(
    () => GetDailySpinningUseCase(
      sl<TrainingRepository>(),
      sl<TimezoneProvider>(),
    ),
  );

  // Presentation BLoCs
  sl.registerLazySingleton<AuthBloc>(
    () => AuthBloc(
      restoreSession: sl<RestoreSessionUseCase>(),
      signInWithGoogle: sl<SignInWithGoogleUseCase>(),
      signOut: sl<SignOutUseCase>(),
      getBiometricSummary: sl<GetBiometricSummaryUseCase>(),
    ),
  );
  sl.registerFactory<OnboardingBloc>(
    () => OnboardingBloc(
      upsertBiometricProfile: sl<UpsertBiometricProfileUseCase>(),
    ),
  );
  sl.registerFactory<WeightLogBloc>(
    () => WeightLogBloc(
      logWeight: sl<LogWeightUseCase>(),
    ),
  );
  sl.registerFactory<DailyIntakeBloc>(
    () => DailyIntakeBloc(
      getDailyIntake: sl<GetDailyIntakeUseCase>(),
      logWater: sl<LogWaterUseCase>(),
      deleteMeal: sl<DeleteMealUseCase>(),
    ),
  );
  sl.registerFactory<MealEntryBloc>(
    () => MealEntryBloc(
      estimateMealPhoto: sl<EstimateMealPhotoUseCase>(),
      logMeal: sl<LogMealUseCase>(),
    ),
  );
  sl.registerFactory<FoodCatalogBloc>(
    () => FoodCatalogBloc(
      searchFoods: sl<SearchFoodsUseCase>(),
      createFood: sl<CreateFoodUseCase>(),
      listFavorites: sl<ListFavoriteMealsUseCase>(),
      createFavorite: sl<CreateFavoriteMealUseCase>(),
      deleteFavorite: sl<DeleteFavoriteMealUseCase>(),
      listFrequentFoods: sl<ListFrequentFoodsUseCase>(),
    ),
  );
  sl.registerFactory<BarcodeLookupCubit>(
    () => BarcodeLookupCubit(
      lookupFoodByBarcode: sl<LookupFoodByBarcodeUseCase>(),
      extractNutritionLabel: sl<ExtractNutritionLabelUseCase>(),
    ),
  );
  sl.registerFactory<MealScheduleCubit>(
    () => MealScheduleCubit(
      repository: sl<MealScheduleRepository>(),
      notificationService: sl<MealScheduleNotificationService>(),
    ),
  );
  sl.registerFactory<RecipesCubit>(
    () => RecipesCubit(sl<RecipeRepository>()),
  );
  sl.registerFactory<WaterReminderBloc>(
    () => WaterReminderBloc(
      getReminder: sl<GetWaterReminderUseCase>(),
      upsertReminder: sl<UpsertWaterReminderUseCase>(),
      scheduler: sl<WaterReminderScheduler>(),
    ),
  );
  sl.registerFactory<DailyActivitiesBloc>(
    () => DailyActivitiesBloc(
      getDailyActivities: sl<GetDailyActivitiesUseCase>(),
      logActivity: sl<LogActivityUseCase>(),
      deleteActivity: sl<DeleteActivityUseCase>(),
    ),
  );
  sl.registerFactory<ProgressAnalyticsBloc>(
    () => ProgressAnalyticsBloc(
      getProgressAnalytics: sl<GetProgressAnalyticsUseCase>(),
      getWeeklyAdherence: sl<GetWeeklyAdherenceUseCase>(),
      getCalendar: sl<GetCalendarUseCase>(),
      getMilestones: sl<GetMilestonesUseCase>(),
      listProgressPhotos: sl<ListProgressPhotosUseCase>(),
      createProgressPhoto: sl<CreateProgressPhotoUseCase>(),
      deleteProgressPhoto: sl<DeleteProgressPhotoUseCase>(),
      localPhotoStore: sl<ProgressPhotoLocalStore>(),
    ),
  );
  sl.registerFactory<HealthSyncBloc>(
    () => HealthSyncBloc(
      syncHealthConnect: sl<SyncHealthConnectUseCase>(),
      getDailyMetric: sl<GetDailyHealthMetricUseCase>(),
      saveManualMetric: sl<SaveManualHealthMetricUseCase>(),
    ),
  );
  sl.registerFactory<TrainingBloc>(
    () => TrainingBloc(
      searchExercises: sl<SearchExercisesUseCase>(),
      createExercise: sl<CreateExerciseUseCase>(),
      listWeeklyRoutines: sl<ListWeeklyRoutinesUseCase>(),
      upsertRoutineDay: sl<UpsertRoutineDayUseCase>(),
      startWorkoutSession: sl<StartWorkoutSessionUseCase>(),
      logWorkoutSet: sl<LogWorkoutSetUseCase>(),
      finishWorkoutSession: sl<FinishWorkoutSessionUseCase>(),
      getExerciseHistory: sl<GetExerciseHistoryUseCase>(),
      logSpinning: sl<LogSpinningUseCase>(),
      getDailySpinning: sl<GetDailySpinningUseCase>(),
    ),
  );
}
