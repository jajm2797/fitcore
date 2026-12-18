package repository

import (
	"context"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

// PostgresMealScheduleRepository implements repository.MealScheduleRepository using GORM and PostgreSQL.
type PostgresMealScheduleRepository struct {
	db *gorm.DB
}

// NewPostgresMealScheduleRepository constructs a PostgresMealScheduleRepository.
func NewPostgresMealScheduleRepository(db *gorm.DB) *PostgresMealScheduleRepository {
	return &PostgresMealScheduleRepository{db: db}
}

// ListByUser returns all saved meal schedules for a user ordered by scheduled_time ascending.
func (r *PostgresMealScheduleRepository) ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.MealSchedule, error) {
	var rows []model.MealScheduleModel
	err := r.db.WithContext(ctx).
		Where("user_id = ?", userID).
		Order("scheduled_time ASC, created_at ASC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.MealSchedule, 0, len(rows))
	for _, row := range rows {
		out = append(out, row.ToDomain())
	}
	return out, nil
}

// ReplaceAllForUser atomically replaces all meal schedules for a user inside a transaction.
func (r *PostgresMealScheduleRepository) ReplaceAllForUser(
	ctx context.Context,
	userID uuid.UUID,
	schedules []entity.MealSchedule,
) ([]entity.MealSchedule, error) {
	now := time.Now().UTC()
	var result []entity.MealSchedule

	err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("user_id = ?", userID).Delete(&model.MealScheduleModel{}).Error; err != nil {
			return err
		}
		if len(schedules) == 0 {
			result = []entity.MealSchedule{}
			return nil
		}

		models := make([]model.MealScheduleModel, 0, len(schedules))
		for _, s := range schedules {
			s.UserID = userID
			s.CreatedAt = now
			s.UpdatedAt = now
			models = append(models, model.MealScheduleFromDomain(&s))
		}
		if err := tx.Create(&models).Error; err != nil {
			return err
		}
		result = make([]entity.MealSchedule, 0, len(models))
		for _, m := range models {
			result = append(result, m.ToDomain())
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}
