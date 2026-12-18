package analytics

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// ListProgressPhotosUseCase lists local progress photo metadata for the authenticated user.
type ListProgressPhotosUseCase struct {
	repo repository.ProgressPhotoRepository
}

// NewListProgressPhotosUseCase constructs a ListProgressPhotosUseCase.
func NewListProgressPhotosUseCase(repo repository.ProgressPhotoRepository) *ListProgressPhotosUseCase {
	return &ListProgressPhotosUseCase{repo: repo}
}

// Execute returns all progress photo metadata records owned by userID.
func (uc *ListProgressPhotosUseCase) Execute(ctx context.Context, userID uuid.UUID) ([]entity.ProgressPhoto, error) {
	return uc.repo.ListByUser(ctx, userID)
}

// CreateProgressPhotoInput holds validated metadata for a local progress photo.
type CreateProgressPhotoInput struct {
	UserID           uuid.UUID
	FileName         string
	Category         entity.ProgressPhotoCategory
	WeightKgSnapshot *float64
	TakenAt          *time.Time
}

// CreateProgressPhotoUseCase persists metadata for a locally stored progress photo.
type CreateProgressPhotoUseCase struct {
	repo repository.ProgressPhotoRepository
}

// NewCreateProgressPhotoUseCase constructs a CreateProgressPhotoUseCase.
func NewCreateProgressPhotoUseCase(repo repository.ProgressPhotoRepository) *CreateProgressPhotoUseCase {
	return &CreateProgressPhotoUseCase{repo: repo}
}

// Execute validates and stores local progress photo metadata.
func (uc *CreateProgressPhotoUseCase) Execute(ctx context.Context, in CreateProgressPhotoInput) (*entity.ProgressPhoto, error) {
	takenAt := time.Now().UTC()
	if in.TakenAt != nil {
		takenAt = in.TakenAt.UTC()
	}
	photo := &entity.ProgressPhoto{
		UserID:           in.UserID,
		FileName:         in.FileName,
		Category:         in.Category,
		WeightKgSnapshot: in.WeightKgSnapshot,
		TakenAt:          takenAt,
	}
	if err := photo.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, photo); err != nil {
		return nil, err
	}
	return photo, nil
}

// DeleteProgressPhotoUseCase deletes a progress photo metadata record owned by userID.
type DeleteProgressPhotoUseCase struct {
	repo repository.ProgressPhotoRepository
}

// NewDeleteProgressPhotoUseCase constructs a DeleteProgressPhotoUseCase.
func NewDeleteProgressPhotoUseCase(repo repository.ProgressPhotoRepository) *DeleteProgressPhotoUseCase {
	return &DeleteProgressPhotoUseCase{repo: repo}
}

// Execute deletes photoID scoped to userID.
func (uc *DeleteProgressPhotoUseCase) Execute(ctx context.Context, userID, photoID uuid.UUID) error {
	return uc.repo.DeleteByIDAndUser(ctx, photoID, userID)
}
