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

var (
	_ domainrepo.MealLogRepository      = (*PostgresMealLogRepository)(nil)
	_ domainrepo.HydrationLogRepository = (*PostgresHydrationLogRepository)(nil)
)

// PostgresMealLogRepository implements repository.MealLogRepository using GORM.
type PostgresMealLogRepository struct {
	db *gorm.DB
}

// NewPostgresMealLogRepository constructs a PostgresMealLogRepository.
func NewPostgresMealLogRepository(db *gorm.DB) *PostgresMealLogRepository {
	return &PostgresMealLogRepository{db: db}
}

// Create inserts a new meal log and updates the domain entity with generated ID and timestamps.
func (r *PostgresMealLogRepository) Create(ctx context.Context, entry *entity.MealLog) error {
	m := model.MealLogFromDomain(entry)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*entry = *m.ToDomain()
	return nil
}

// ListByUserAndDateRange returns meal logs for userID within [start, end), ordered by logged_at DESC.
func (r *PostgresMealLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.MealLog, error) {
	var rows []model.MealLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND logged_at >= ? AND logged_at < ?", userID, start, end).
		Order("logged_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.MealLog, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// DeleteByIDAndUser deletes a meal log scoped to userID, returning ErrMealLogNotFound if none matched.
func (r *PostgresMealLogRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.MealLogModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrMealLogNotFound
	}
	return nil
}

// PostgresHydrationLogRepository implements repository.HydrationLogRepository using GORM.
type PostgresHydrationLogRepository struct {
	db *gorm.DB
}

// NewPostgresHydrationLogRepository constructs a PostgresHydrationLogRepository.
func NewPostgresHydrationLogRepository(db *gorm.DB) *PostgresHydrationLogRepository {
	return &PostgresHydrationLogRepository{db: db}
}

// Create inserts a new hydration log and updates the domain entity with generated ID and timestamps.
func (r *PostgresHydrationLogRepository) Create(ctx context.Context, entry *entity.HydrationLog) error {
	m := model.HydrationLogFromDomain(entry)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*entry = *m.ToDomain()
	return nil
}

// ListByUserAndDateRange returns hydration logs for userID within [start, end), ordered by logged_at DESC.
func (r *PostgresHydrationLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.HydrationLog, error) {
	var rows []model.HydrationLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND logged_at >= ? AND logged_at < ?", userID, start, end).
		Order("logged_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.HydrationLog, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}
