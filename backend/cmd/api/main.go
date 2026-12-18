package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
	_ "time/tzdata"

	appactivities "github.com/jajm2797/fitcore/backend/internal/application/activities"
	appanalytics "github.com/jajm2797/fitcore/backend/internal/application/analytics"
	appanthro "github.com/jajm2797/fitcore/backend/internal/application/anthropometry"
	appauth "github.com/jajm2797/fitcore/backend/internal/application/auth"
	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	appnutrition "github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	apptraining "github.com/jajm2797/fitcore/backend/internal/application/training"
	"github.com/jajm2797/fitcore/backend/internal/config"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/ai"
	infranutrition "github.com/jajm2797/fitcore/backend/internal/infrastructure/nutrition"
	gormdb "github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/migrator"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	slog.SetDefault(log)
	if err := run(log); err != nil {
		safeErr := migrator.SanitizeError(err, os.Getenv("DATABASE_URL"), os.Getenv("DIRECT_DATABASE_URL"))
		log.Error("fatal", "err", safeErr)
		os.Exit(1)
	}
}

func run(log *slog.Logger) error {
	cfg, err := config.Load()
	if err != nil {
		return err
	}
	if cfg.AutoMigrateOnStartup {
		migrationDSN := cfg.DatabaseURL
		if cfg.DirectDatabaseURL != "" {
			migrationDSN = cfg.DirectDatabaseURL
		}
		version, dirty, err := migrator.UpWithVersion(migrationDSN)
		if err != nil {
			return err
		}
		log.Info("database migrations verified", "schema_version", version, "dirty", dirty)
	}
	db, err := gormdb.Open(cfg.DatabaseURL)
	if err != nil {
		return migrator.SanitizeError(err, cfg.DatabaseURL, cfg.DirectDatabaseURL)
	}

	// Composition root: repository -> domain service -> use case -> handler -> router.
	userRepo := repository.NewPostgresUserRepository(db)
	refreshRepo := repository.NewPostgresRefreshTokenRepository(db)
	biometricsRepo := repository.NewPostgresBiometricsRepository(db)
	weightLogRepo := repository.NewPostgresWeightLogRepository(db)
	mealLogRepo := repository.NewPostgresMealLogRepository(db)
	hydrationLogRepo := repository.NewPostgresHydrationLogRepository(db)
	foodRepo := repository.NewPostgresFoodRepository(db)
	favoriteMealRepo := repository.NewPostgresFavoriteMealRepository(db)
	waterReminderRepo := repository.NewPostgresWaterReminderRepository(db)
	mealScheduleRepo := repository.NewPostgresMealScheduleRepository(db)
	recipeRepo := repository.NewPostgresRecipeRepository(db)
	activityLogRepo := repository.NewPostgresActivityLogRepository(db)
	exerciseRepo := repository.NewPostgresExerciseRepository(db)
	routineRepo := repository.NewPostgresRoutineRepository(db)
	workoutRepo := repository.NewPostgresWorkoutRepository(db)
	spinningRepo := repository.NewPostgresSpinningRepository(db)
	healthMetricsRepo := repository.NewPostgresHealthMetricsRepository(db)
	progressPhotoRepo := repository.NewPostgresProgressPhotoRepository(db)
	metabolicCalc := service.NewMetabolicCalculator()
	adherenceEval := service.NewAdherenceEvaluator()
	foodEstimator := ai.NewGeminiFoodEstimator(
		cfg.GeminiAPIKey,
		cfg.GeminiVisionModel,
		ai.WithLogger(log),
		ai.WithAppEnv(cfg.AppEnv),
	)
	if cfg.GeminiAPIKey == "" {
		log.Warn("GEMINI_API_KEY not set: /nutrition/estimate-photo will return 503", "model", cfg.GeminiVisionModel)
	} else {
		log.Info("gemini food estimator configured", "model", cfg.GeminiVisionModel, "app_env", cfg.AppEnv)
	}

	jwtProvider := security.NewJWTProvider(cfg.JWTSecret).
		WithRefreshSecret(cfg.JWTRefreshSecret)
	googleVerifier := security.NewGoogleTokenVerifier(cfg.GoogleClientID)
	if cfg.GoogleClientID == "" {
		log.Warn("GOOGLE_CLIENT_ID not set: /auth/google will reject every token")
	}

	router := fchttp.NewRouter(fchttp.Handlers{
		Health: handler.NewHealthHandler(apphealth.NewCheckUseCase(repository.NewHealthRepository(db))),
		HealthMetrics: handler.NewHealthMetricsHandler(
			apphealth.NewSyncHealthMetricsUseCase(healthMetricsRepo),
			apphealth.NewGetDailyHealthMetricUseCase(healthMetricsRepo),
		),
		Auth: handler.NewAuthHandler(
			appauth.NewAuthenticateWithGoogleUseCase(googleVerifier, userRepo, refreshRepo, jwtProvider),
			appauth.NewRefreshSessionUseCase(userRepo, refreshRepo, jwtProvider),
		),
		Users: handler.NewUserHandler(appauth.NewGetCurrentUserUseCase(userRepo)),
		Biometrics: handler.NewBiometricsHandler(
			appanthro.NewUpsertBiometricProfileUseCase(biometricsRepo, weightLogRepo, metabolicCalc),
			appanthro.NewGetBiometricSummaryUseCase(biometricsRepo, weightLogRepo, metabolicCalc),
			appanthro.NewLogWeightUseCase(weightLogRepo),
			appanthro.NewListWeightLogsUseCase(weightLogRepo),
		),
		Nutrition: handler.NewNutritionHandler(
			appnutrition.NewLogMealUseCase(mealLogRepo),
			appnutrition.NewDeleteMealUseCase(mealLogRepo),
			appnutrition.NewEstimateMealPhotoUseCase(foodEstimator),
			appnutrition.NewLogHydrationUseCase(hydrationLogRepo),
			appnutrition.NewGetDailyIntakeUseCase(mealLogRepo, hydrationLogRepo, weightLogRepo, activityLogRepo).
				WithSpinningRepository(spinningRepo),
		).WithCopyMeals(
			appnutrition.NewCopyMealsUseCase(mealLogRepo),
		),
		Foods: handler.NewFoodsHandler(
			appnutrition.NewSearchFoodsUseCase(foodRepo),
			appnutrition.NewCreateFoodUseCase(foodRepo),
			appnutrition.NewListFavoriteMealsUseCase(favoriteMealRepo),
			appnutrition.NewCreateFavoriteMealUseCase(favoriteMealRepo),
			appnutrition.NewDeleteFavoriteMealUseCase(favoriteMealRepo),
		).WithBarcodeLookup(
			appnutrition.NewLookupFoodByBarcodeUseCase(
				infranutrition.NewOpenFoodFactsClient(),
			),
		).WithFrequentFoods(
			appnutrition.NewListFrequentFoodsUseCase(mealLogRepo),
		).WithNutritionLabelOCR(
			appnutrition.NewExtractNutritionLabelUseCase(foodEstimator),
		).WithFoodTextParser(
			appnutrition.NewParseMealTextUseCase(foodEstimator),
		),
		WaterReminders: handler.NewWaterRemindersHandler(
			appnutrition.NewGetWaterReminderUseCase(waterReminderRepo),
			appnutrition.NewUpsertWaterReminderUseCase(waterReminderRepo),
		),
		MealSchedules: handler.NewMealSchedulesHandler(
			appnutrition.NewListMealSchedulesUseCase(mealScheduleRepo),
			appnutrition.NewUpsertMealSchedulesUseCase(mealScheduleRepo),
		),
		Recipes: handler.NewRecipesHandler(
			appnutrition.NewCreateRecipeUseCase(recipeRepo),
			appnutrition.NewListRecipesUseCase(recipeRepo),
			appnutrition.NewGetRecipeUseCase(recipeRepo),
			appnutrition.NewUpdateRecipeUseCase(recipeRepo),
			appnutrition.NewDeleteRecipeUseCase(recipeRepo),
			appnutrition.NewLogRecipeUseCase(recipeRepo, mealLogRepo),
		),
		Activities: handler.NewActivitiesHandler(
			appactivities.NewLogActivityUseCase(activityLogRepo),
			appactivities.NewGetDailyActivitiesUseCase(activityLogRepo),
			appactivities.NewDeleteActivityUseCase(activityLogRepo),
		),
		Analytics: handler.NewAnalyticsHandler(
			appanalytics.NewGetProgressAnalyticsUseCase(
				biometricsRepo,
				weightLogRepo,
				mealLogRepo,
				activityLogRepo,
				metabolicCalc,
			).WithSpinningRepository(spinningRepo),
		).WithWeeklyAdherence(
			appanalytics.NewGetWeeklyAdherenceUseCase(
				biometricsRepo,
				weightLogRepo,
				mealLogRepo,
				hydrationLogRepo,
				activityLogRepo,
				routineRepo,
				workoutRepo,
				spinningRepo,
				healthMetricsRepo,
				metabolicCalc,
				adherenceEval,
			),
		).WithCalendar(
			appanalytics.NewGetCalendarUseCase(
				biometricsRepo,
				weightLogRepo,
				mealLogRepo,
				hydrationLogRepo,
				metabolicCalc,
			),
		).WithMilestones(
			appanalytics.NewGetMilestonesUseCase(
				weightLogRepo,
				mealLogRepo,
				hydrationLogRepo,
				activityLogRepo,
				workoutRepo,
				spinningRepo,
			),
		),
		ProgressPhotos: handler.NewProgressPhotosHandler(
			appanalytics.NewListProgressPhotosUseCase(progressPhotoRepo),
			appanalytics.NewCreateProgressPhotoUseCase(progressPhotoRepo),
			appanalytics.NewDeleteProgressPhotoUseCase(progressPhotoRepo),
		),
		Training: handler.NewTrainingHandler(
			apptraining.NewSearchExercisesUseCase(exerciseRepo),
			apptraining.NewCreateExerciseUseCase(exerciseRepo),
			apptraining.NewListWeeklyRoutinesUseCase(routineRepo),
			apptraining.NewUpsertRoutineDayUseCase(routineRepo, exerciseRepo),
			apptraining.NewStartWorkoutSessionUseCase(workoutRepo, routineRepo),
			apptraining.NewLogWorkoutSetUseCase(workoutRepo, exerciseRepo),
			apptraining.NewFinishWorkoutSessionUseCase(workoutRepo),
			apptraining.NewGetExerciseHistoryUseCase(workoutRepo, exerciseRepo),
			apptraining.NewLogSpinningSessionUseCase(spinningRepo, weightLogRepo),
			apptraining.NewGetDailySpinningUseCase(spinningRepo),
		),
		Tokens: jwtProvider,
	})

	srv := &http.Server{
		Addr:              "0.0.0.0:" + cfg.HTTPPort,
		Handler:           router,
		ReadHeaderTimeout: 5 * time.Second,
	}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		_ = srv.Shutdown(shutdownCtx)
	}()

	log.Info("api listening", "port", cfg.HTTPPort)
	if err := srv.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}
