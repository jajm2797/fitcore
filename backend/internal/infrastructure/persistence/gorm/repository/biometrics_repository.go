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
	domrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

// PostgresBiometricsRepository implements repository.BiometricsRepository using GORM.
type PostgresBiometricsRepository struct {
	db *gorm.DB
}

var _ domrepo.BiometricsRepository = (*PostgresBiometricsRepository)(nil)

// NewPostgresBiometricsRepository constructs a PostgresBiometricsRepository.
func NewPostgresBiometricsRepository(db *gorm.DB) *PostgresBiometricsRepository {
	return &PostgresBiometricsRepository{db: db}
}

// Upsert creates or updates the user's biometric profile keyed by user_id and syncs persisted fields back into b.
func (r *PostgresBiometricsRepository) Upsert(ctx context.Context, b *entity.UserBiometrics) error {
	m := model.UserBiometricsFromDomain(b)
	err := r.db.WithContext(ctx).
		Clauses(clause.OnConflict{
			Columns: []clause.Column{{Name: "user_id"}},
			DoUpdates: clause.AssignmentColumns([]string{
				"birth_date",
				"biological_sex",
				"height_cm",
				"activity_level",
				"goal_type",
				"updated_at",
			}),
		}).
		Create(&m).Error
	if err != nil {
		return err
	}

	var persisted model.UserBiometricsModel
	if err := r.db.WithContext(ctx).Where("user_id = ?", b.UserID).First(&persisted).Error; err != nil {
		return err
	}
	*b = *persisted.ToDomain()
	return nil
}

// FindByUserID retrieves the biometric profile for userID or returns domain.ErrBiometricsNotFound.
func (r *PostgresBiometricsRepository) FindByUserID(ctx context.Context, userID uuid.UUID) (*entity.UserBiometrics, error) {
	var m model.UserBiometricsModel
	err := r.db.WithContext(ctx).Where("user_id = ?", userID).First(&m).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, domain.ErrBiometricsNotFound
	}
	if err != nil {
		return nil, err
	}
	return m.ToDomain(), nil
}

// PostgresWeightLogRepository implements repository.WeightLogRepository using GORM.
type PostgresWeightLogRepository struct {
	db *gorm.DB
}

var _ domrepo.WeightLogRepository = (*PostgresWeightLogRepository)(nil)

// NewPostgresWeightLogRepository constructs a PostgresWeightLogRepository.
func NewPostgresWeightLogRepository(db *gorm.DB) *PostgresWeightLogRepository {
	return &PostgresWeightLogRepository{db: db}
}

// Create inserts a new weight log entry and assigns its generated UUIDv7 back to log.
func (r *PostgresWeightLogRepository) Create(ctx context.Context, log *entity.WeightLog) error {
	m := model.WeightLogFromDomain(log)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*log = *m.ToDomain()
	return nil
}

// FindLatestByUserID returns the most recent weight log ordered by recorded_at DESC, created_at DESC.
func (r *PostgresWeightLogRepository) FindLatestByUserID(ctx context.Context, userID uuid.UUID) (*entity.WeightLog, error) {
	var m model.WeightLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ?", userID).
		Order("recorded_at DESC, created_at DESC").
		First(&m).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, domain.ErrWeightLogNotFound
	}
	if err != nil {
		return nil, err
	}
	return m.ToDomain(), nil
}

// ListByUserID returns paginated weight logs ordered by recorded_at DESC, created_at DESC.
func (r *PostgresWeightLogRepository) ListByUserID(ctx context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, error) {
	var rows []model.WeightLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ?", userID).
		Order("recorded_at DESC, created_at DESC").
		Limit(limit).
		Offset(offset).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	result := make([]entity.WeightLog, 0, len(rows))
	for _, row := range rows {
		result = append(result, *row.ToDomain())
	}
	return result, nil
}

// ListByUserAndDateRange returns weight logs for userID within [start, end), ordered chronologically.
func (r *PostgresWeightLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.WeightLog, error) {
	var rows []model.WeightLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND recorded_at >= ? AND recorded_at < ?", userID, start, end).
		Order("recorded_at ASC, created_at ASC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	result := make([]entity.WeightLog, 0, len(rows))
	for _, row := range rows {
		result = append(result, *row.ToDomain())
	}
	return result, nil
}
