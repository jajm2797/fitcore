package nutrition

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

const (
	DefaultFoodSearchLimit    = 25
	MaxFoodSearchLimit        = 50
	DefaultFrequentFoodsLimit = 10
	MaxFrequentFoodsLimit     = 10
)

// ListFrequentFoodsUseCase returns a user's top frequently/recently logged foods for one-tap logging.
type ListFrequentFoodsUseCase struct {
	repo repository.FrequentFoodRepository
}

// NewListFrequentFoodsUseCase constructs a ListFrequentFoodsUseCase.
func NewListFrequentFoodsUseCase(repo repository.FrequentFoodRepository) *ListFrequentFoodsUseCase {
	return &ListFrequentFoodsUseCase{repo: repo}
}

// Execute returns up to 10 frequent foods for userID.
func (uc *ListFrequentFoodsUseCase) Execute(ctx context.Context, userID uuid.UUID, limit int) ([]entity.FrequentFood, error) {
	if userID == uuid.Nil {
		return nil, domain.NewValidationError("user_id is required")
	}
	if limit <= 0 {
		limit = DefaultFrequentFoodsLimit
	} else if limit > MaxFrequentFoodsLimit {
		limit = MaxFrequentFoodsLimit
	}
	return uc.repo.ListFrequentByUser(ctx, userID, limit)
}

// SearchFoodsUseCase searches global catalog and user-owned custom foods.
type SearchFoodsUseCase struct {
	repo repository.FoodRepository
}

// NewSearchFoodsUseCase constructs a SearchFoodsUseCase.
func NewSearchFoodsUseCase(repo repository.FoodRepository) *SearchFoodsUseCase {
	return &SearchFoodsUseCase{repo: repo}
}

// Execute returns matching foods for userID, clamping limit to [1, 50] (default 25).
func (uc *SearchFoodsUseCase) Execute(ctx context.Context, userID uuid.UUID, query string, limit int) ([]entity.Food, error) {
	if userID == uuid.Nil {
		return nil, domain.NewValidationError("user_id is required")
	}
	if limit <= 0 {
		limit = DefaultFoodSearchLimit
	} else if limit > MaxFoodSearchLimit {
		limit = MaxFoodSearchLimit
	}
	return uc.repo.Search(ctx, userID, query, limit)
}

// CreateFoodInput carries validated fields for creating a custom food item.
type CreateFoodInput struct {
	UserID          uuid.UUID
	Name            string
	Brand           *string
	CaloriesPer100g float64
	ProteinPer100g  float64
	CarbsPer100g    float64
	FatPer100g      float64
	IsFavorite      bool
}

// CreateFoodUseCase creates a custom food scoped to the authenticated user.
type CreateFoodUseCase struct {
	repo repository.FoodRepository
}

// NewCreateFoodUseCase constructs a CreateFoodUseCase.
func NewCreateFoodUseCase(repo repository.FoodRepository) *CreateFoodUseCase {
	return &CreateFoodUseCase{repo: repo}
}

// Execute validates and persists a custom food item.
func (uc *CreateFoodUseCase) Execute(ctx context.Context, in CreateFoodInput) (*entity.Food, error) {
	uid := in.UserID
	food := &entity.Food{
		UserID:          &uid,
		Name:            in.Name,
		Brand:           in.Brand,
		CaloriesPer100g: in.CaloriesPer100g,
		ProteinPer100g:  in.ProteinPer100g,
		CarbsPer100g:    in.CarbsPer100g,
		FatPer100g:      in.FatPer100g,
		IsFavorite:      in.IsFavorite,
		Source:          entity.FoodSourceCustom,
	}
	if err := food.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, food); err != nil {
		return nil, err
	}
	return food, nil
}
