package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// HealthMetricsRepository defines persistence operations for daily wearable metrics.
type HealthMetricsRepository interface {
	UpsertBatch(ctx context.Context, metrics []entity.HealthDailyMetric) error
	FindByUserAndDate(ctx context.Context, userID uuid.UUID, metricDate string) (*entity.HealthDailyMetric, error)
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, startDate, endDate string) ([]entity.HealthDailyMetric, error)
}
