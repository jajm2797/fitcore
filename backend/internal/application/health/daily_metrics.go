package health

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

const maxSyncBatchSize = 31

// SyncHealthMetricsInput carries one or more daily wearable metrics to upsert for a user.
type SyncHealthMetricsInput struct {
	UserID   uuid.UUID
	Location *time.Location
	Metrics  []entity.HealthDailyMetric
}

// SyncHealthMetricsUseCase validates and idempotently upserts daily Health Connect metrics.
type SyncHealthMetricsUseCase struct {
	repo repository.HealthMetricsRepository
}

// NewSyncHealthMetricsUseCase constructs a SyncHealthMetricsUseCase.
func NewSyncHealthMetricsUseCase(repo repository.HealthMetricsRepository) *SyncHealthMetricsUseCase {
	return &SyncHealthMetricsUseCase{repo: repo}
}

// Execute validates and upserts the provided daily metrics scoped to UserID.
func (uc *SyncHealthMetricsUseCase) Execute(
	ctx context.Context,
	in SyncHealthMetricsInput,
) ([]entity.HealthDailyMetric, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if len(in.Metrics) == 0 {
		return nil, domain.NewValidationError("at least one health metric is required")
	}
	if len(in.Metrics) > maxSyncBatchSize {
		return nil, domain.NewValidationError("cannot sync more than 31 days per request")
	}
	loc := in.Location
	if loc == nil {
		loc = time.UTC
	}
	nowLocal := time.Now().In(loc)
	nowUTC := time.Now().UTC()

	out := make([]entity.HealthDailyMetric, len(in.Metrics))
	for i, m := range in.Metrics {
		m.UserID = in.UserID
		if m.SyncedAt.IsZero() {
			m.SyncedAt = nowUTC
		}
		if err := m.Validate(nowLocal); err != nil {
			return nil, err
		}
		out[i] = m
	}

	if err := uc.repo.UpsertBatch(ctx, out); err != nil {
		return nil, err
	}
	return out, nil
}

// GetDailyHealthMetricUseCase retrieves synced wearable metrics for a specific local date.
type GetDailyHealthMetricUseCase struct {
	repo repository.HealthMetricsRepository
}

// NewGetDailyHealthMetricUseCase constructs a GetDailyHealthMetricUseCase.
func NewGetDailyHealthMetricUseCase(repo repository.HealthMetricsRepository) *GetDailyHealthMetricUseCase {
	return &GetDailyHealthMetricUseCase{repo: repo}
}

// Execute returns the synced HealthDailyMetric for userID on metricDate (YYYY-MM-DD).
func (uc *GetDailyHealthMetricUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	metricDate string,
) (*entity.HealthDailyMetric, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if _, err := time.Parse("2006-01-02", metricDate); err != nil {
		return nil, domain.NewValidationError("date must be YYYY-MM-DD")
	}
	return uc.repo.FindByUserAndDate(ctx, userID, metricDate)
}
