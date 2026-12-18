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

const milestonesLookbackDays = 400

// GetMilestonesUseCase computes real streaks, current-week dots, and unlocked milestone badges.
type GetMilestonesUseCase struct {
	weights    repository.WeightLogRepository
	meals      repository.MealLogRepository
	hydration  repository.HydrationLogRepository
	activities repository.ActivityLogRepository
	workouts   repository.WorkoutRepository
	spinning   repository.SpinningRepository
}

// NewGetMilestonesUseCase constructs a GetMilestonesUseCase.
func NewGetMilestonesUseCase(
	weights repository.WeightLogRepository,
	meals repository.MealLogRepository,
	hydration repository.HydrationLogRepository,
	activities repository.ActivityLogRepository,
	workouts repository.WorkoutRepository,
	spinning repository.SpinningRepository,
) *GetMilestonesUseCase {
	return &GetMilestonesUseCase{
		weights:    weights,
		meals:      meals,
		hydration:  hydration,
		activities: activities,
		workouts:   workouts,
		spinning:   spinning,
	}
}

// Execute computes streaks and badges strictly from the authenticated user's persisted logs.
func (uc *GetMilestonesUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	loc *time.Location,
) (*entity.MilestonesReport, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	nowLocal := time.Now().In(loc)
	todayStart := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)
	startUTC := todayStart.AddDate(0, 0, -milestonesLookbackDays).UTC()
	endUTC := todayStart.AddDate(0, 0, 1).UTC()

	meals, err := uc.meals.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	hydration, err := uc.hydration.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}
	activities, err := uc.activities.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
	if err != nil {
		return nil, err
	}

	var workouts []entity.WorkoutSession
	if uc.workouts != nil {
		workouts, err = uc.workouts.ListFinishedByUserAndDateRange(ctx, userID, startUTC, endUTC)
		if err != nil {
			return nil, err
		}
	}

	var spinning []entity.SpinningSession
	if uc.spinning != nil {
		spinning, err = uc.spinning.ListByUserAndDateRange(ctx, userID, startUTC, endUTC)
		if err != nil {
			return nil, err
		}
	}

	var latestWeightPtr *float64
	if uc.weights != nil {
		latest, wErr := uc.weights.FindLatestByUserID(ctx, userID)
		if wErr != nil && !errors.Is(wErr, domain.ErrWeightLogNotFound) {
			return nil, wErr
		}
		if latest != nil {
			w := latest.WeightKg
			latestWeightPtr = &w
		}
	}
	hydrationTargetMl := entity.ComputeHydrationTargetMl(latestWeightPtr)

	report := service.ComputeMilestones(service.MilestonesInput{
		NowLocal:          nowLocal,
		Location:          loc,
		HydrationTargetMl: hydrationTargetMl,
		MealLogs:          meals,
		HydrationLogs:     hydration,
		WorkoutSessions:   workouts,
		SpinningSessions:  spinning,
		ActivityLogs:      activities,
	})
	return &report, nil
}
