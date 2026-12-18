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

// GetCalendarUseCase returns daily calorie/water adherence rings across a date range (max 62 days).
type GetCalendarUseCase struct {
	biometrics repository.BiometricsRepository
	weights    repository.WeightLogRepository
	meals      repository.MealLogRepository
	hydration  repository.HydrationLogRepository
	calc       *service.MetabolicCalculator
}

// NewGetCalendarUseCase constructs a GetCalendarUseCase.
func NewGetCalendarUseCase(
	biometrics repository.BiometricsRepository,
	weights repository.WeightLogRepository,
	meals repository.MealLogRepository,
	hydration repository.HydrationLogRepository,
	calc *service.MetabolicCalculator,
) *GetCalendarUseCase {
	return &GetCalendarUseCase{
		biometrics: biometrics,
		weights:    weights,
		meals:      meals,
		hydration:  hydration,
		calc:       calc,
	}
}

// Execute computes daily calendar ring summaries for [startDay, endDay] inclusive in loc.
func (uc *GetCalendarUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	startDay, endDay time.Time,
	loc *time.Location,
) (*entity.CalendarRangeSummary, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	startNorm := time.Date(startDay.Year(), startDay.Month(), startDay.Day(), 0, 0, 0, 0, loc)
	endNorm := time.Date(endDay.Year(), endDay.Month(), endDay.Day(), 0, 0, 0, 0, loc)
	if endNorm.Before(startNorm) {
		return nil, domain.NewValidationError("end date must be on or after start date")
	}
	daysSpan := int(endNorm.Sub(startNorm)/(24*time.Hour)) + 1
	if daysSpan > service.MaxCalendarRangeDays {
		return nil, domain.NewValidationError("date range must not exceed 62 days")
	}

	startUTC := startNorm.UTC()
	endUTC := endNorm.AddDate(0, 0, 1).UTC()

	meals, err := uc.meals.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	hydration, err := uc.hydration.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}

	caloriesTarget := 0.0
	if uc.biometrics != nil && uc.weights != nil && uc.calc != nil {
		bio, bioErr := uc.biometrics.FindByUserID(ctx, userID)
		if bioErr != nil && !errors.Is(bioErr, domain.ErrBiometricsNotFound) {
			return nil, bioErr
		}
		latestWeight, wErr := uc.weights.FindLatestByUserID(ctx, userID)
		if wErr != nil && !errors.Is(wErr, domain.ErrWeightLogNotFound) {
			return nil, wErr
		}
		if bio != nil && latestWeight != nil {
			if metrics, mErr := uc.calc.CalculateAll(*bio, latestWeight.WeightKg, time.Now().In(loc)); mErr == nil {
				caloriesTarget = float64(metrics.TargetCalories)
			}
		}
	}

	summary := service.BuildCalendarRange(startNorm, endNorm, loc, caloriesTarget, meals, hydration)
	return &summary, nil
}
