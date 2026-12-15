package repository

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var _ domainrepo.HealthMetricsRepository = (*PostgresHealthMetricsRepository)(nil)

// PostgresHealthMetricsRepository implements repository.HealthMetricsRepository using GORM.
type PostgresHealthMetricsRepository struct {
	db *gorm.DB
}

// NewPostgresHealthMetricsRepository constructs a PostgresHealthMetricsRepository.
func NewPostgresHealthMetricsRepository(db *gorm.DB) *PostgresHealthMetricsRepository {
	return &PostgresHealthMetricsRepository{db: db}
}

// UpsertBatch idempotently inserts or updates daily wearable metrics keyed by (user_id, metric_date).
func (r *PostgresHealthMetricsRepository) UpsertBatch(ctx context.Context, metrics []entity.HealthDailyMetric) error {
	if len(metrics) == 0 {
		return nil
	}
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		for i := range metrics {
			m, err := model.HealthDailyMetricFromDomain(&metrics[i])
			if err != nil {
				return err
			}
			if m.SyncedAt.IsZero() {
				m.SyncedAt = time.Now().UTC()
			}
			err = tx.Clauses(clause.OnConflict{
				Columns: []clause.Column{{Name: "user_id"}, {Name: "metric_date"}},
				DoUpdates: clause.AssignmentColumns([]string{
					"steps",
					"active_calories",
					"avg_heart_rate",
					"sleep_minutes",
					"source_app",
					"synced_at",
				}),
			}).Create(&m).Error
			if err != nil {
				return err
			}

			var persisted model.HealthDailyMetricModel
			if err := tx.Where("user_id = ? AND metric_date = ?", m.UserID, m.MetricDate).First(&persisted).Error; err != nil {
				return err
			}
			metrics[i] = *persisted.ToDomain()
		}
		return nil
	})
}

// FindByUserAndDate retrieves a synced daily metric for userID on metricDate (YYYY-MM-DD).
func (r *PostgresHealthMetricsRepository) FindByUserAndDate(
	ctx context.Context,
	userID uuid.UUID,
	metricDate string,
) (*entity.HealthDailyMetric, error) {
	parsedDate, err := time.Parse("2006-01-02", metricDate)
	if err != nil {
		return nil, domain.NewValidationError("metric_date must be YYYY-MM-DD")
	}
	var m model.HealthDailyMetricModel
	err = r.db.WithContext(ctx).
		Where("user_id = ? AND metric_date = ?", userID, parsedDate.UTC()).
		First(&m).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, domain.ErrHealthMetricNotFound
	}
	if err != nil {
		return nil, err
	}
	return m.ToDomain(), nil
}

// ListByUserAndDateRange returns synced metrics for userID within [startDate, endDate] inclusive.
func (r *PostgresHealthMetricsRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	startDate, endDate string,
) ([]entity.HealthDailyMetric, error) {
	start, err := time.Parse("2006-01-02", startDate)
	if err != nil {
		return nil, domain.NewValidationError("startDate must be YYYY-MM-DD")
	}
	end, err := time.Parse("2006-01-02", endDate)
	if err != nil {
		return nil, domain.NewValidationError("endDate must be YYYY-MM-DD")
	}

	var rows []model.HealthDailyMetricModel
	err = r.db.WithContext(ctx).
		Where("user_id = ? AND metric_date >= ? AND metric_date <= ?", userID, start.UTC(), end.UTC()).
		Order("metric_date ASC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.HealthDailyMetric, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}
