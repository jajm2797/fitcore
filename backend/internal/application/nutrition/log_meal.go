// Package nutrition implements use cases for meal logging, AI photo estimation, and hydration tracking.
package nutrition

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// LogMealInput carries the parameters to create a meal log entry.
type LogMealInput struct {
	UserID   uuid.UUID
	MealType entity.MealType
	Name     string
	Source   entity.MealSource
	Calories float64
	ProteinG float64
	CarbsG   float64
	FatsG    float64
	Notes    *string
	LoggedAt *time.Time
}

// LogMealUseCase validates and persists a meal log.
type LogMealUseCase struct {
	meals repository.MealLogRepository
	now   func() time.Time
}

// NewLogMealUseCase constructs a LogMealUseCase.
func NewLogMealUseCase(meals repository.MealLogRepository) *LogMealUseCase {
	return &LogMealUseCase{
		meals: meals,
		now:   func() time.Time { return time.Now().UTC() },
	}
}

// Execute validates the input and persists the meal log.
func (uc *LogMealUseCase) Execute(ctx context.Context, in LogMealInput) (*entity.MealLog, error) {
	now := uc.now()
	loggedAt := now
	if in.LoggedAt != nil {
		loggedAt = in.LoggedAt.UTC()
	}

	entry := &entity.MealLog{
		UserID:    in.UserID,
		MealType:  in.MealType,
		Name:      in.Name,
		Source:    in.Source,
		Calories:  in.Calories,
		ProteinG:  in.ProteinG,
		CarbsG:    in.CarbsG,
		FatsG:     in.FatsG,
		Notes:     in.Notes,
		LoggedAt:  loggedAt,
		CreatedAt: now,
	}
	if err := entry.Validate(); err != nil {
		return nil, err
	}
	if err := uc.meals.Create(ctx, entry); err != nil {
		return nil, err
	}
	return entry, nil
}
