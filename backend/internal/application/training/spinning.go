package training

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

// LogSpinningSessionInput holds fields to log a spinning session.
type LogSpinningSessionInput struct {
	UserID          uuid.UUID
	DurationMinutes int
	ResistanceLevel int
	AvgHeartRate    *int
	Notes           *string
	PerformedAt     *time.Time
}

// LogSpinningSessionUseCase estimates calories burned server-side and stores a spinning session.
type LogSpinningSessionUseCase struct {
	spinning repository.SpinningRepository
	weights  repository.WeightLogRepository
}

// NewLogSpinningSessionUseCase constructs a LogSpinningSessionUseCase.
func NewLogSpinningSessionUseCase(
	spinning repository.SpinningRepository,
	weights repository.WeightLogRepository,
) *LogSpinningSessionUseCase {
	return &LogSpinningSessionUseCase{
		spinning: spinning,
		weights:  weights,
	}
}

// Execute computes estimated calories burned using the user's latest weight and persists the session.
func (uc *LogSpinningSessionUseCase) Execute(ctx context.Context, in LogSpinningSessionInput) (*entity.SpinningSession, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}

	weightKg := 70.0
	if uc.weights != nil {
		latest, err := uc.weights.FindLatestByUserID(ctx, in.UserID)
		if err != nil && !errors.Is(err, domain.ErrWeightLogNotFound) {
			return nil, err
		}
		if latest != nil && latest.WeightKg > 0 {
			weightKg = latest.WeightKg
		}
	}

	performedAt := time.Now().UTC()
	if in.PerformedAt != nil {
		performedAt = in.PerformedAt.UTC()
	}

	calories := entity.EstimateSpinningCalories(weightKg, in.DurationMinutes, in.ResistanceLevel, in.AvgHeartRate)
	session := &entity.SpinningSession{
		UserID:          in.UserID,
		DurationMinutes: in.DurationMinutes,
		ResistanceLevel: in.ResistanceLevel,
		AvgHeartRate:    in.AvgHeartRate,
		CaloriesBurned:  calories,
		Notes:           in.Notes,
		PerformedAt:     performedAt,
	}
	if err := session.Validate(); err != nil {
		return nil, err
	}
	if err := uc.spinning.Create(ctx, session); err != nil {
		return nil, err
	}
	return session, nil
}

// GetDailySpinningUseCase aggregates spinning sessions for a single local date.
type GetDailySpinningUseCase struct {
	spinning repository.SpinningRepository
}

// NewGetDailySpinningUseCase constructs a GetDailySpinningUseCase.
func NewGetDailySpinningUseCase(spinning repository.SpinningRepository) *GetDailySpinningUseCase {
	return &GetDailySpinningUseCase{spinning: spinning}
}

// Execute returns the daily spinning summary for the local date in loc.
func (uc *GetDailySpinningUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	localDate time.Time,
	loc *time.Location,
) (*entity.DailySpinningSummary, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if loc == nil {
		loc = time.UTC
	}

	d := localDate.In(loc)
	dayStart := time.Date(d.Year(), d.Month(), d.Day(), 0, 0, 0, 0, loc)
	dayEnd := dayStart.AddDate(0, 0, 1)

	sessions, err := uc.spinning.ListByUserAndDateRange(ctx, userID, dayStart.UTC(), dayEnd.UTC())
	if err != nil {
		return nil, err
	}

	var totalBurned float64
	totalDuration := 0
	for _, s := range sessions {
		totalBurned += s.CaloriesBurned
		totalDuration += s.DurationMinutes
	}

	return &entity.DailySpinningSummary{
		Date:                 dayStart.Format("2006-01-02"),
		TotalCaloriesBurned:  math.Round(totalBurned*10) / 10,
		TotalDurationMinutes: totalDuration,
		Sessions:             sessions,
	}, nil
}
