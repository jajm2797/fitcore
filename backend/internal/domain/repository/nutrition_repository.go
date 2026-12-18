package repository

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// MealLogRepository defines persistence operations for meal logs.
type MealLogRepository interface {
	Create(ctx context.Context, entry *entity.MealLog) error
	CreateBatch(ctx context.Context, entries []entity.MealLog) error
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, start, end time.Time) ([]entity.MealLog, error)
	DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error
}

// FrequentFoodRepository defines read-only queries for a user's frequently logged foods.
type FrequentFoodRepository interface {
	ListFrequentByUser(ctx context.Context, userID uuid.UUID, limit int) ([]entity.FrequentFood, error)
}

// HydrationLogRepository defines persistence operations for hydration logs.
type HydrationLogRepository interface {
	Create(ctx context.Context, entry *entity.HydrationLog) error
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, start, end time.Time) ([]entity.HydrationLog, error)
}
