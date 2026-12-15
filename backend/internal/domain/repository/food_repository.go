package repository

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// FoodRepository defines persistence operations for catalog and custom foods.
type FoodRepository interface {
	Search(ctx context.Context, userID uuid.UUID, query string, limit int) ([]entity.Food, error)
	Create(ctx context.Context, food *entity.Food) error
}

// FavoriteMealRepository defines persistence operations for user favorite meals.
type FavoriteMealRepository interface {
	ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.FavoriteMeal, error)
	Create(ctx context.Context, fav *entity.FavoriteMeal) error
	DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error
}
