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

	appanthro "github.com/jajm2797/fitcore/backend/internal/application/anthropometry"
	appauth "github.com/jajm2797/fitcore/backend/internal/application/auth"
	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/config"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	gormdb "github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/migrator"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	if err := run(log); err != nil {
		log.Error("fatal", "err", err)
		os.Exit(1)
	}
}

func run(log *slog.Logger) error {
	cfg, err := config.Load()
	if err != nil {
		return err
	}
	if os.Getenv("MIGRATE_ON_START") != "false" {
		log.Info("running migrations")
		if err := migrator.Up(cfg.DatabaseURL); err != nil {
			return err
		}
	}
	db, err := gormdb.Open(cfg.DatabaseURL)
	if err != nil {
		return err
	}

	// Composition root: repository -> domain service -> use case -> handler -> router.
	userRepo := repository.NewPostgresUserRepository(db)
	refreshRepo := repository.NewPostgresRefreshTokenRepository(db)
	biometricsRepo := repository.NewPostgresBiometricsRepository(db)
	weightLogRepo := repository.NewPostgresWeightLogRepository(db)
	metabolicCalc := service.NewMetabolicCalculator()

	jwtProvider := security.NewJWTProvider(cfg.JWTSecret)
	googleVerifier := security.NewGoogleTokenVerifier(cfg.GoogleClientID)
	if cfg.GoogleClientID == "" {
		log.Warn("GOOGLE_CLIENT_ID not set: /auth/google will reject every token")
	}

	router := fchttp.NewRouter(fchttp.Handlers{
		Health: handler.NewHealthHandler(apphealth.NewCheckUseCase(repository.NewHealthRepository(db))),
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
		Tokens: jwtProvider,
	})

	srv := &http.Server{
		Addr:              ":" + cfg.HTTPPort,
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
