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

// GetDailyIntakeUseCase aggregates meals, hydration, and activities for a single local date.
type GetDailyIntakeUseCase struct {
	meals      repository.MealLogRepository
	hydration  repository.HydrationLogRepository
	weights    repository.WeightLogRepository
	activities repository.ActivityLogRepository
	spinning   repository.SpinningRepository
}

// WithSpinningRepository attaches a SpinningRepository so spinning calories are reflected in daily balance.
func (uc *GetDailyIntakeUseCase) WithSpinningRepository(spinning repository.SpinningRepository) *GetDailyIntakeUseCase {
	uc.spinning = spinning
	return uc
}

// NewGetDailyIntakeUseCase constructs a GetDailyIntakeUseCase.
func NewGetDailyIntakeUseCase(
	meals repository.MealLogRepository,
	hydration repository.HydrationLogRepository,
	weights repository.WeightLogRepository,
	activities repository.ActivityLogRepository,
) *GetDailyIntakeUseCase {
	return &GetDailyIntakeUseCase{
		meals:      meals,
		hydration:  hydration,
		weights:    weights,
		activities: activities,
	}
}

// Execute returns the daily nutrition, hydration, and activity summary for the local date in loc.
func (uc *GetDailyIntakeUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	localDate time.Time,
	loc *time.Location,
) (*entity.DailyIntakeSummary, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	d := localDate.In(loc)
	dayStart := time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, loc)
	dayEnd := dayStart.AddDate(0, 0, 1)
	startUTC := dayStart.UTC()
	endUTC := dayEnd.UTC()

	meals, err := uc.meals.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	hydrationLogs, err := uc.hydration.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}

	var activityLogs []entity.ActivityLog
	if uc.activities != nil {
		activityLogs, err = uc.activities.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
		if err != nil {
			return nil, err
		}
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

	var totalBurned float64
	for _, a := range activityLogs {
		totalBurned += a.CaloriesBurned
	}
	if uc.spinning != nil {
		spinningLogs, err := uc.spinning.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
		if err != nil {
			return nil, err
		}
		for _, s := range spinningLogs {
			totalBurned += s.CaloriesBurned
		}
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
		CaloriesBurned:    round1(totalBurned),
		Activities:        activityLogs,
		HydrationTotalMl:  hydrationTotal,
		HydrationTargetMl: entity.ComputeHydrationTargetMl(latestWeightKg),
		HydrationLogs:     hydrationLogs,
	}, nil
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}
