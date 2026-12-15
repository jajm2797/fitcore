package analytics

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// GetWeeklyAdherenceUseCase aggregates 7-day adherence, wearable averages, and 14-day plateau status.
type GetWeeklyAdherenceUseCase struct {
	biometrics    repository.BiometricsRepository
	weights       repository.WeightLogRepository
	meals         repository.MealLogRepository
	hydration     repository.HydrationLogRepository
	activities    repository.ActivityLogRepository
	routines      repository.RoutineRepository
	workouts      repository.WorkoutRepository
	spinning      repository.SpinningRepository
	healthMetrics repository.HealthMetricsRepository
	calc          *service.MetabolicCalculator
	evaluator     *service.AdherenceEvaluator
}

// NewGetWeeklyAdherenceUseCase constructs a GetWeeklyAdherenceUseCase.
func NewGetWeeklyAdherenceUseCase(
	biometrics repository.BiometricsRepository,
	weights repository.WeightLogRepository,
	meals repository.MealLogRepository,
	hydration repository.HydrationLogRepository,
	activities repository.ActivityLogRepository,
	routines repository.RoutineRepository,
	workouts repository.WorkoutRepository,
	spinning repository.SpinningRepository,
	healthMetrics repository.HealthMetricsRepository,
	calc *service.MetabolicCalculator,
	evaluator *service.AdherenceEvaluator,
) *GetWeeklyAdherenceUseCase {
	return &GetWeeklyAdherenceUseCase{
		biometrics:    biometrics,
		weights:       weights,
		meals:         meals,
		hydration:     hydration,
		activities:    activities,
		routines:      routines,
		workouts:      workouts,
		spinning:      spinning,
		healthMetrics: healthMetrics,
		calc:          calc,
		evaluator:     evaluator,
	}
}

// Execute computes the 7-day adherence report and plateau alert for userID in loc.
func (uc *GetWeeklyAdherenceUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	loc *time.Location,
) (*entity.WeeklyAdherenceReport, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	nowLocal := time.Now().In(loc)
	todayStart := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)
	start7 := todayStart.AddDate(0, 0, -6)
	endWindow := todayStart.AddDate(0, 0, 1)

	start7UTC := start7.UTC()
	endUTC := endWindow.UTC()
	weightStartUTC := todayStart.AddDate(0, 0, -90).UTC()

	mealLogs, err := uc.meals.ListByUserAndDateRange(ctx, userID, start7UTC, endUTC)
	if err != nil {
		return nil, err
	}
	hydrationLogs, err := uc.hydration.ListByUserAndDateRange(ctx, userID, start7UTC, endUTC)
	if err != nil {
		return nil, err
	}
	activityLogs, err := uc.activities.ListByUserAndDateRange(ctx, userID, start7UTC, endUTC)
	if err != nil {
		return nil, err
	}
	weightLogs, err := uc.weights.ListByUserAndDateRange(ctx, userID, weightStartUTC, endUTC)
	if err != nil {
		return nil, err
	}

	var routines []entity.WeeklyRoutine
	if uc.routines != nil {
		routines, err = uc.routines.ListByUser(ctx, userID)
		if err != nil {
			return nil, err
		}
	}

	var workoutSessions []entity.WorkoutSession
	if uc.workouts != nil {
		workoutSessions, err = uc.workouts.ListFinishedByUserAndDateRange(ctx, userID, start7UTC, endUTC)
		if err != nil {
			return nil, err
		}
	}

	var spinningSessions []entity.SpinningSession
	if uc.spinning != nil {
		spinningSessions, err = uc.spinning.ListByUserAndDateRange(ctx, userID, start7UTC, endUTC)
		if err != nil {
			return nil, err
		}
	}

	var healthMetrics []entity.HealthDailyMetric
	if uc.healthMetrics != nil {
		healthMetrics, err = uc.healthMetrics.ListByUserAndDateRange(
			ctx,
			userID,
			start7.Format("2006-01-02"),
			todayStart.Format("2006-01-02"),
		)
		if err != nil {
			return nil, err
		}
	}

	var latestWeightKg float64
	if len(weightLogs) > 0 {
		latestWeightKg = weightLogs[len(weightLogs)-1].WeightKg
	} else if uc.weights != nil {
		latest, err := uc.weights.FindLatestByUserID(ctx, userID)
		if err != nil && !errors.Is(err, domain.ErrWeightLogNotFound) {
			return nil, err
		}
		if latest != nil {
			latestWeightKg = latest.WeightKg
		}
	}

	caloriesTarget := 0.0
	if uc.biometrics != nil && uc.calc != nil && latestWeightKg > 0 {
		bio, err := uc.biometrics.FindByUserID(ctx, userID)
		if err != nil && !errors.Is(err, domain.ErrBiometricsNotFound) {
			return nil, err
		}
		if bio != nil {
			if metrics, err := uc.calc.CalculateAll(*bio, latestWeightKg, nowLocal); err == nil {
				caloriesTarget = float64(metrics.TargetCalories)
			}
		}
	}

	var latestWeightPtr *float64
	if latestWeightKg > 0 {
		latestWeightPtr = &latestWeightKg
	}
	hydrationTargetMl := entity.ComputeHydrationTargetMl(latestWeightPtr)
	eval := uc.evaluator
	if eval == nil {
		eval = service.NewAdherenceEvaluator()
	}

	report := eval.Evaluate(service.AdherenceInput{
		NowLocal:          nowLocal,
		Location:          loc,
		CaloriesTarget:    caloriesTarget,
		HydrationTargetMl: hydrationTargetMl,
		MealLogs:          mealLogs,
		HydrationLogs:     hydrationLogs,
		Routines:          routines,
		WorkoutSessions:   workoutSessions,
		SpinningSessions:  spinningSessions,
		ActivityLogs:      activityLogs,
		WeightLogs:        weightLogs,
		HealthMetrics:     healthMetrics,
	})
	return &report, nil
}
