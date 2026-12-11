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

	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/config"
	gormdb "github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/migrator"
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

	// Composition root: repository -> use case -> handler -> router.
	repo := repository.NewHealthRepository(db)
	uc := apphealth.NewCheckUseCase(repo)
	router := fchttp.NewRouter(handler.NewHealthHandler(uc))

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
