package nutrition

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// ListFavoriteMealsUseCase lists saved favorite meals for a user.
type ListFavoriteMealsUseCase struct {
	repo repository.FavoriteMealRepository
}

// NewListFavoriteMealsUseCase constructs a ListFavoriteMealsUseCase.
func NewListFavoriteMealsUseCase(repo repository.FavoriteMealRepository) *ListFavoriteMealsUseCase {
	return &ListFavoriteMealsUseCase{repo: repo}
}

// Execute returns all favorite meals owned by userID.
func (uc *ListFavoriteMealsUseCase) Execute(ctx context.Context, userID uuid.UUID) ([]entity.FavoriteMeal, error) {
	if userID == uuid.Nil {
		return nil, domain.NewValidationError("user_id is required")
	}
	return uc.repo.ListByUser(ctx, userID)
}

// CreateFavoriteMealInput carries parameters for saving a favorite meal.
type CreateFavoriteMealInput struct {
	UserID   uuid.UUID
	MealType entity.MealType
	Name     string
	Calories float64
	ProteinG float64
	CarbsG   float64
	FatsG    float64
}

// CreateFavoriteMealUseCase validates and saves a favorite meal template.
type CreateFavoriteMealUseCase struct {
	repo repository.FavoriteMealRepository
}

// NewCreateFavoriteMealUseCase constructs a CreateFavoriteMealUseCase.
func NewCreateFavoriteMealUseCase(repo repository.FavoriteMealRepository) *CreateFavoriteMealUseCase {
	return &CreateFavoriteMealUseCase{repo: repo}
}

// Execute validates and persists a favorite meal for the user.
func (uc *CreateFavoriteMealUseCase) Execute(ctx context.Context, in CreateFavoriteMealInput) (*entity.FavoriteMeal, error) {
	fav := &entity.FavoriteMeal{
		UserID:   in.UserID,
		MealType: in.MealType,
		Name:     in.Name,
		Calories: in.Calories,
		ProteinG: in.ProteinG,
		CarbsG:   in.CarbsG,
		FatsG:    in.FatsG,
	}
	if err := fav.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, fav); err != nil {
		return nil, err
	}
	return fav, nil
}

// DeleteFavoriteMealUseCase deletes a favorite meal owned by the user.
type DeleteFavoriteMealUseCase struct {
	repo repository.FavoriteMealRepository
}

// NewDeleteFavoriteMealUseCase constructs a DeleteFavoriteMealUseCase.
func NewDeleteFavoriteMealUseCase(repo repository.FavoriteMealRepository) *DeleteFavoriteMealUseCase {
	return &DeleteFavoriteMealUseCase{repo: repo}
}

// Execute deletes favoriteID only if it belongs to userID.
func (uc *DeleteFavoriteMealUseCase) Execute(ctx context.Context, userID, favoriteID uuid.UUID) error {
	if userID == uuid.Nil || favoriteID == uuid.Nil {
		return domain.NewValidationError("user_id and id are required")
	}
	return uc.repo.DeleteByIDAndUser(ctx, favoriteID, userID)
}
