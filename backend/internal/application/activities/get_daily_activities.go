package activities

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// GetDailyActivitiesUseCase aggregates activity logs for a single local date.
type GetDailyActivitiesUseCase struct {
	repo repository.ActivityLogRepository
}

// NewGetDailyActivitiesUseCase constructs a GetDailyActivitiesUseCase.
func NewGetDailyActivitiesUseCase(repo repository.ActivityLogRepository) *GetDailyActivitiesUseCase {
	return &GetDailyActivitiesUseCase{repo: repo}
}

// Execute returns the daily activity summary for the local date in loc.
func (uc *GetDailyActivitiesUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	localDate time.Time,
	loc *time.Location,
) (*entity.DailyActivitySummary, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	d := localDate.In(loc)
	dayStart := time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, loc)
	dayEnd := dayStart.AddDate(0, 0, 1)

	entries, err := uc.repo.ListByUserAndDateRange(ctx, userID, dayStart.UTC(), dayEnd.UTC())
	if err != nil {
		return nil, err
	}

	var totalBurned float64
	totalDuration := 0
	for _, a := range entries {
		totalBurned += a.CaloriesBurned
		totalDuration += a.DurationMinutes
	}

	return &entity.DailyActivitySummary{
		Date:                 dayStart.Format("2006-01-02"),
		TotalCaloriesBurned:  round1(totalBurned),
		TotalDurationMinutes: totalDuration,
		Activities:           entries,
	}, nil
}
