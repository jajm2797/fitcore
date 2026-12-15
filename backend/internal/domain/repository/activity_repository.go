package repository

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ActivityLogRepository defines persistence operations for workout and activity logs.
type ActivityLogRepository interface {
	Create(ctx context.Context, entry *entity.ActivityLog) error
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, start, end time.Time) ([]entity.ActivityLog, error)
	DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error
}
