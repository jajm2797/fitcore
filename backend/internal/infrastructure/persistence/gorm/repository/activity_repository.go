package repository

import (
	"context"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var _ domainrepo.ActivityLogRepository = (*PostgresActivityLogRepository)(nil)

// PostgresActivityLogRepository implements repository.ActivityLogRepository using GORM.
type PostgresActivityLogRepository struct {
	db *gorm.DB
}

// NewPostgresActivityLogRepository constructs a PostgresActivityLogRepository.
func NewPostgresActivityLogRepository(db *gorm.DB) *PostgresActivityLogRepository {
	return &PostgresActivityLogRepository{db: db}
}

// Create inserts a new activity log and updates the domain entity with generated ID and timestamps.
func (r *PostgresActivityLogRepository) Create(ctx context.Context, entry *entity.ActivityLog) error {
	m := model.ActivityLogFromDomain(entry)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*entry = *m.ToDomain()
	return nil
}

// ListByUserAndDateRange returns activity logs for userID within [start, end), ordered by performed_at DESC.
func (r *PostgresActivityLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.ActivityLog, error) {
	var rows []model.ActivityLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND performed_at >= ? AND performed_at < ?", userID, start, end).
		Order("performed_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.ActivityLog, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// DeleteByIDAndUser deletes an activity log scoped to userID, returning ErrActivityLogNotFound if none matched.
func (r *PostgresActivityLogRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.ActivityLogModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrActivityLogNotFound
	}
	return nil
}
