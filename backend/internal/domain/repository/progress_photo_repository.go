package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ProgressPhotoRepository defines persistence operations for local progress photo metadata.
type ProgressPhotoRepository interface {
	Create(ctx context.Context, photo *entity.ProgressPhoto) error
	ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.ProgressPhoto, error)
	DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error
}
