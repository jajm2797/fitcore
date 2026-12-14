package nutrition

import (
	"context"
	"errors"
	"math"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// GetDailyIntakeUseCase aggregates meals and hydration for a single UTC date.
type GetDailyIntakeUseCase struct {
	meals     repository.MealLogRepository
	hydration repository.HydrationLogRepository
	weights   repository.WeightLogRepository
}

// NewGetDailyIntakeUseCase constructs a GetDailyIntakeUseCase.
func NewGetDailyIntakeUseCase(
	meals repository.MealLogRepository,
	hydration repository.HydrationLogRepository,
	weights repository.WeightLogRepository,
) *GetDailyIntakeUseCase {
	return &GetDailyIntakeUseCase{
		meals:     meals,
		hydration: hydration,
		weights:   weights,
	}
}

// Execute returns the daily nutrition and hydration summary for dateUTC (normalized to 00:00:00 UTC).
func (uc *GetDailyIntakeUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	dateUTC time.Time,
) (*entity.DailyIntakeSummary, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}

	dayStart := time.Date(dateUTC.UTC().Year(), dateUTC.UTC().Month(), dateUTC.UTC().Day(), 0, 0, 0, 0, time.UTC)
	dayEnd := dayStart.Add(24 * time.Hour)

	meals, err := uc.meals.ListByUserAndDateRange(ctx, userID, dayStart, dayEnd)
	if err != nil {
		return nil, err
	}
	hydrationLogs, err := uc.hydration.ListByUserAndDateRange(ctx, userID, dayStart, dayEnd)
	if err != nil {
		return nil, err
	}

	var latestWeightKg *float64
	if uc.weights != nil {
		latest, err := uc.weights.FindLatestByUserID(ctx, userID)
		if err != nil && !errors.Is(err, domain.ErrWeightLogNotFound) {
			return nil, err
		}
		if latest != nil {
			w := latest.WeightKg
			latestWeightKg = &w
		}
	}

	var totalCal, totalPro, totalCarbs, totalFats float64
	for _, m := range meals {
		totalCal += m.Calories
		totalPro += m.ProteinG
		totalCarbs += m.CarbsG
		totalFats += m.FatsG
	}

	hydrationTotal := 0
	for _, h := range hydrationLogs {
		hydrationTotal += h.AmountMl
	}

	return &entity.DailyIntakeSummary{
		Date:              dayStart.Format("2006-01-02"),
		TotalCalories:     round1(totalCal),
		TotalProteinG:     round1(totalPro),
		TotalCarbsG:       round1(totalCarbs),
		TotalFatsG:        round1(totalFats),
		Meals:             meals,
		HydrationTotalMl:  hydrationTotal,
		HydrationTargetMl: entity.ComputeHydrationTargetMl(latestWeightKg),
		HydrationLogs:     hydrationLogs,
	}, nil
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}
