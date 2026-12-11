package anthropometry

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// LogWeightInput holds user input for recording a new weight and body-composition measurement.
type LogWeightInput struct {
	UserID     uuid.UUID
	WeightKg   float64
	BodyFatPct *float64
	WaistCm    *float64
	Notes      *string
	RecordedAt *time.Time
}

// LogWeightUseCase validates and stores a new weight log entry.
type LogWeightUseCase struct {
	weights repository.WeightLogRepository
	now     func() time.Time
}

// NewLogWeightUseCase constructs a LogWeightUseCase.
func NewLogWeightUseCase(weights repository.WeightLogRepository) *LogWeightUseCase {
	return &LogWeightUseCase{
		weights: weights,
		now:     func() time.Time { return time.Now().UTC() },
	}
}

// Execute validates and persists a weight log entry.
func (uc *LogWeightUseCase) Execute(ctx context.Context, in LogWeightInput) (*entity.WeightLog, error) {
	now := uc.now()
	recordedAt := now
	if in.RecordedAt != nil && !in.RecordedAt.IsZero() {
		recordedAt = in.RecordedAt.UTC()
	}

	entry := &entity.WeightLog{
		UserID:     in.UserID,
		WeightKg:   in.WeightKg,
		BodyFatPct: in.BodyFatPct,
		WaistCm:    in.WaistCm,
		Notes:      in.Notes,
		RecordedAt: recordedAt,
		CreatedAt:  now,
	}
	if err := entry.Validate(); err != nil {
		return nil, err
	}
	if err := uc.weights.Create(ctx, entry); err != nil {
		return nil, fmt.Errorf("create weight log: %w", err)
	}
	return entry, nil
}
