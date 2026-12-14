package nutrition

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// LogHydrationInput carries the parameters to record water intake.
type LogHydrationInput struct {
	UserID   uuid.UUID
	AmountMl int
	LoggedAt *time.Time
}

// LogHydrationUseCase validates and persists a hydration log.
type LogHydrationUseCase struct {
	hydration repository.HydrationLogRepository
	now       func() time.Time
}

// NewLogHydrationUseCase constructs a LogHydrationUseCase.
func NewLogHydrationUseCase(hydration repository.HydrationLogRepository) *LogHydrationUseCase {
	return &LogHydrationUseCase{
		hydration: hydration,
		now:       func() time.Time { return time.Now().UTC() },
	}
}

// Execute validates and persists the hydration log entry.
func (uc *LogHydrationUseCase) Execute(ctx context.Context, in LogHydrationInput) (*entity.HydrationLog, error) {
	now := uc.now()
	loggedAt := now
	if in.LoggedAt != nil {
		loggedAt = in.LoggedAt.UTC()
	}

	entry := &entity.HydrationLog{
		UserID:    in.UserID,
		AmountMl:  in.AmountMl,
		LoggedAt:  loggedAt,
		CreatedAt: now,
	}
	if err := entry.Validate(); err != nil {
		return nil, err
	}
	if err := uc.hydration.Create(ctx, entry); err != nil {
		return nil, err
	}
	return entry, nil
}
