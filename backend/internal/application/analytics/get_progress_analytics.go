package analytics

import (
	"context"
	"errors"
	"math"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// GetProgressAnalyticsUseCase aggregates weight/BMI trends and daily calorie adherence over a window.
type GetProgressAnalyticsUseCase struct {
	biometrics repository.BiometricsRepository
	weights    repository.WeightLogRepository
	meals      repository.MealLogRepository
	activities repository.ActivityLogRepository
	spinning   repository.SpinningRepository
	calc       *service.MetabolicCalculator
}

// WithSpinningRepository attaches a SpinningRepository so spinning calories are included in daily burned totals.
func (uc *GetProgressAnalyticsUseCase) WithSpinningRepository(spinning repository.SpinningRepository) *GetProgressAnalyticsUseCase {
	uc.spinning = spinning
	return uc
}

// NewGetProgressAnalyticsUseCase constructs a GetProgressAnalyticsUseCase.
func NewGetProgressAnalyticsUseCase(
	biometrics repository.BiometricsRepository,
	weights repository.WeightLogRepository,
	meals repository.MealLogRepository,
	activities repository.ActivityLogRepository,
	calc *service.MetabolicCalculator,
) *GetProgressAnalyticsUseCase {
	return &GetProgressAnalyticsUseCase{
		biometrics: biometrics,
		weights:    weights,
		meals:      meals,
		activities: activities,
		calc:       calc,
	}
}

// Execute returns weight/BMI trend points and daily calorie adherence for days in {7, 14, 30, 90}.
func (uc *GetProgressAnalyticsUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	days int,
	loc *time.Location,
) (*entity.ProgressAnalytics, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if !isAllowedWindowDays(days) {
		return nil, domain.NewValidationError("days must be one of 7, 14, 30, 90")
	}
	if loc == nil {
		loc = time.UTC
	}

	nowLocal := time.Now().In(loc)
	todayStart := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)
	windowStart := todayStart.AddDate(0, 0, -(days - 1))
	windowEnd := todayStart.AddDate(0, 0, 1)

	startUTC := windowStart.UTC()
	endUTC := windowEnd.UTC()

	weightLogs, err := uc.weights.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	mealLogs, err := uc.meals.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	activityLogs, err := uc.activities.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}

	var bio *entity.UserBiometrics
	if uc.biometrics != nil {
		b, err := uc.biometrics.FindByUserID(ctx, userID)
		if err != nil && !errors.Is(err, domain.ErrBiometricsNotFound) {
			return nil, err
		}
		bio = b
	}

	caloriesTarget := 0.0
	if bio != nil && uc.calc != nil {
		var refWeight *float64
		if len(weightLogs) > 0 {
			w := weightLogs[len(weightLogs)-1].WeightKg
			refWeight = &w
		} else if uc.weights != nil {
			latest, err := uc.weights.FindLatestByUserID(ctx, userID)
			if err != nil && !errors.Is(err, domain.ErrWeightLogNotFound) {
				return nil, err
			}
			if latest != nil {
				w := latest.WeightKg
				refWeight = &w
			}
		}
		if refWeight != nil {
			if metrics, err := uc.calc.CalculateAll(*bio, *refWeight, nowLocal); err == nil {
				caloriesTarget = float64(metrics.TargetCalories)
			}
		}
	}

	weightTrend := make([]entity.WeightTrendPoint, 0, len(weightLogs))
	for _, w := range weightLogs {
		var bmiPtr *float64
		if bio != nil && bio.HeightCm > 0 && uc.calc != nil {
			if bmi, _, err := uc.calc.CalculateBMI(w.WeightKg, bio.HeightCm); err == nil {
				bmiVal := bmi
				bmiPtr = &bmiVal
			}
		}
		weightTrend = append(weightTrend, entity.WeightTrendPoint{
			Date:       w.RecordedAt.In(loc).Format("2006-01-02"),
			WeightKg:   round1(w.WeightKg),
			BMI:        bmiPtr,
			RecordedAt: w.RecordedAt,
		})
	}

	consumedByDay := make(map[string]float64, days)
	for _, m := range mealLogs {
		dayKey := m.LoggedAt.In(loc).Format("2006-01-02")
		consumedByDay[dayKey] += m.Calories
	}

	burnedByDay := make(map[string]float64, days)
	for _, a := range activityLogs {
		dayKey := a.PerformedAt.In(loc).Format("2006-01-02")
		burnedByDay[dayKey] += a.CaloriesBurned
	}
	if uc.spinning != nil {
		spinningLogs, err := uc.spinning.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
		if err != nil {
			return nil, err
		}
		for _, s := range spinningLogs {
			dayKey := s.PerformedAt.In(loc).Format("2006-01-02")
			burnedByDay[dayKey] += s.CaloriesBurned
		}
	}

	calorieSeries := make([]entity.DailyCalorieAdherencePoint, 0, days)
	for i := 0; i < days; i++ {
		dayKey := windowStart.AddDate(0, 0, i).Format("2006-01-02")
		calorieSeries = append(calorieSeries, entity.DailyCalorieAdherencePoint{
			Date:             dayKey,
			CaloriesConsumed: round1(consumedByDay[dayKey]),
			CaloriesBurned:   round1(burnedByDay[dayKey]),
			CaloriesTarget:   caloriesTarget,
		})
	}

	return &entity.ProgressAnalytics{
		Days:          days,
		Timezone:      loc.String(),
		WeightTrend:   weightTrend,
		CalorieSeries: calorieSeries,
	}, nil
}

func isAllowedWindowDays(days int) bool {
	switch days {
	case 7, 14, 30, 90:
		return true
	default:
		return false
	}
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}
