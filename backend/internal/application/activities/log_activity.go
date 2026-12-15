package activities

import (
	"context"
	"math"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// LogActivityInput contains validated fields to record a workout or physical activity session.
type LogActivityInput struct {
	UserID          uuid.UUID
	ActivityType    entity.ActivityType
	Title           string
	DurationMinutes int
	CaloriesBurned  float64
	Notes           *string
	PerformedAt     *time.Time
}

// LogActivityUseCase creates a new activity log entry.
type LogActivityUseCase struct {
	repo repository.ActivityLogRepository
}

// NewLogActivityUseCase constructs a LogActivityUseCase.
func NewLogActivityUseCase(repo repository.ActivityLogRepository) *LogActivityUseCase {
	return &LogActivityUseCase{repo: repo}
}

// Execute validates and persists a new activity log.
func (uc *LogActivityUseCase) Execute(ctx context.Context, in LogActivityInput) (*entity.ActivityLog, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}

	performedAt := time.Now().UTC()
	if in.PerformedAt != nil && !in.PerformedAt.IsZero() {
		performedAt = in.PerformedAt.UTC()
	}

	entry := &entity.ActivityLog{
		UserID:          in.UserID,
		ActivityType:    in.ActivityType,
		Title:           in.Title,
		DurationMinutes: in.DurationMinutes,
		CaloriesBurned:  round1(in.CaloriesBurned),
		Notes:           in.Notes,
		PerformedAt:     performedAt,
	}
	if err := entry.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, entry); err != nil {
		return nil, err
	}
	return entry, nil
}

func round1(v float64) float64 {
	return math.Round(v*10) / 10
}
