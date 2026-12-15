package nutrition

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// DeleteMealUseCase deletes a meal log owned by the authenticated user.
type DeleteMealUseCase struct {
	meals repository.MealLogRepository
}

// NewDeleteMealUseCase constructs a DeleteMealUseCase.
func NewDeleteMealUseCase(meals repository.MealLogRepository) *DeleteMealUseCase {
	return &DeleteMealUseCase{meals: meals}
}

// Execute deletes mealID if owned by userID, returning domain.ErrMealLogNotFound otherwise.
func (uc *DeleteMealUseCase) Execute(ctx context.Context, userID, mealID uuid.UUID) error {
	if userID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	if mealID == uuid.Nil {
		return domain.NewValidationError("meal id is required")
	}
	return uc.meals.DeleteByIDAndUser(ctx, mealID, userID)
}
