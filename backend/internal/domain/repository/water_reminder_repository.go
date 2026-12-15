package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// WaterReminderRepository defines persistence operations for hydration reminder preferences.
type WaterReminderRepository interface {
	FindByUserID(ctx context.Context, userID uuid.UUID) (*entity.WaterReminder, error)
	Upsert(ctx context.Context, reminder *entity.WaterReminder) error
}
