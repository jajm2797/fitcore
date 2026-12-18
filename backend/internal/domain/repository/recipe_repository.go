package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// RecipeRepository defines persistence operations for user recipes and their ingredients.
type RecipeRepository interface {
	Create(ctx context.Context, recipe *entity.Recipe) error
	ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.Recipe, error)
	GetByIDAndUser(ctx context.Context, id, userID uuid.UUID) (*entity.Recipe, error)
	Update(ctx context.Context, recipe *entity.Recipe) error
	DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error
}
