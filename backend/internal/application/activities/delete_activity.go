package activities

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// DeleteActivityUseCase removes an activity log owned by the authenticated user.
type DeleteActivityUseCase struct {
	repo repository.ActivityLogRepository
}

// NewDeleteActivityUseCase constructs a DeleteActivityUseCase.
func NewDeleteActivityUseCase(repo repository.ActivityLogRepository) *DeleteActivityUseCase {
	return &DeleteActivityUseCase{repo: repo}
}

// Execute deletes activityID if it belongs to userID.
func (uc *DeleteActivityUseCase) Execute(ctx context.Context, userID, activityID uuid.UUID) error {
	if userID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	if activityID == uuid.Nil {
		return domain.NewValidationError("activity id is required")
	}
	return uc.repo.DeleteByIDAndUser(ctx, activityID, userID)
}
