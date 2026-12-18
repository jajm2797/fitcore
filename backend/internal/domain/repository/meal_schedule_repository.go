package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// MealScheduleRepository defines persistence operations for user meal schedules.
type MealScheduleRepository interface {
	ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.MealSchedule, error)
	ReplaceAllForUser(ctx context.Context, userID uuid.UUID, schedules []entity.MealSchedule) ([]entity.MealSchedule, error)
}
