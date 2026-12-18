package repository

import (
	"context"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var _ domainrepo.ProgressPhotoRepository = (*PostgresProgressPhotoRepository)(nil)

// PostgresProgressPhotoRepository implements repository.ProgressPhotoRepository using GORM.
type PostgresProgressPhotoRepository struct {
	db *gorm.DB
}

// NewPostgresProgressPhotoRepository constructs a PostgresProgressPhotoRepository.
func NewPostgresProgressPhotoRepository(db *gorm.DB) *PostgresProgressPhotoRepository {
	return &PostgresProgressPhotoRepository{db: db}
}

// Create inserts a new local progress photo metadata record.
func (r *PostgresProgressPhotoRepository) Create(ctx context.Context, photo *entity.ProgressPhoto) error {
	m := model.ProgressPhotoFromDomain(photo)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*photo = *m.ToDomain()
	return nil
}

// ListByUser returns all progress photo metadata records for userID ordered by taken_at DESC.
func (r *PostgresProgressPhotoRepository) ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.ProgressPhoto, error) {
	var rows []model.ProgressPhotoModel
	err := r.db.WithContext(ctx).
		Where("user_id = ?", userID).
		Order("taken_at DESC, created_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.ProgressPhoto, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// DeleteByIDAndUser deletes a progress photo metadata record scoped to userID.
func (r *PostgresProgressPhotoRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.ProgressPhotoModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrProgressPhotoNotFound
	}
	return nil
}
