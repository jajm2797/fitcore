package repository

import (
	"context"
	"errors"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var _ domainrepo.WaterReminderRepository = (*PostgresWaterReminderRepository)(nil)

// PostgresWaterReminderRepository implements repository.WaterReminderRepository using GORM.
type PostgresWaterReminderRepository struct {
	db *gorm.DB
}

// NewPostgresWaterReminderRepository constructs a PostgresWaterReminderRepository.
func NewPostgresWaterReminderRepository(db *gorm.DB) *PostgresWaterReminderRepository {
	return &PostgresWaterReminderRepository{db: db}
}

// FindByUserID retrieves the water reminder settings for userID or returns domain.ErrWaterReminderNotFound.
func (r *PostgresWaterReminderRepository) FindByUserID(ctx context.Context, userID uuid.UUID) (*entity.WaterReminder, error) {
	var m model.WaterReminderModel
	err := r.db.WithContext(ctx).Where("user_id = ?", userID).First(&m).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, domain.ErrWaterReminderNotFound
	}
	if err != nil {
		return nil, err
	}
	return m.ToDomain(), nil
}

// Upsert creates or updates the user's water reminder settings keyed by user_id and syncs persisted fields back.
func (r *PostgresWaterReminderRepository) Upsert(ctx context.Context, reminder *entity.WaterReminder) error {
	m := model.WaterReminderFromDomain(reminder)
	err := r.db.WithContext(ctx).
		Clauses(clause.OnConflict{
			Columns: []clause.Column{{Name: "user_id"}},
			DoUpdates: clause.AssignmentColumns([]string{
				"start_minute",
				"end_minute",
				"interval_minutes",
				"is_enabled",
				"updated_at",
			}),
		}).
		Create(&m).Error
	if err != nil {
		return err
	}

	var persisted model.WaterReminderModel
	if err := r.db.WithContext(ctx).Where("user_id = ?", reminder.UserID).First(&persisted).Error; err != nil {
		return err
	}
	*reminder = *persisted.ToDomain()
	return nil
}
