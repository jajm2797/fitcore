package nutrition

import (
	"context"
	"fmt"
	"math"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// RecipeIngredientInput represents a single ingredient input for creating or updating a recipe.
type RecipeIngredientInput struct {
	Name     string
	Grams    float64
	Kcal     float64
	ProteinG float64
	CarbsG   float64
	FatG     float64
}

// SaveRecipeInput holds fields for creating or updating a recipe.
type SaveRecipeInput struct {
	ID          uuid.UUID
	UserID      uuid.UUID
	Name        string
	Servings    float64
	Ingredients []RecipeIngredientInput
}

func buildValidatedRecipe(in SaveRecipeInput) (*entity.Recipe, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	ingredients := make([]entity.RecipeIngredient, 0, len(in.Ingredients))
	for idx, ing := range in.Ingredients {
		ingredients = append(ingredients, entity.RecipeIngredient{
			Name:      ing.Name,
			Grams:     ing.Grams,
			Kcal:      ing.Kcal,
			ProteinG:  ing.ProteinG,
			CarbsG:    ing.CarbsG,
			FatG:      ing.FatG,
			SortOrder: idx,
		})
	}
	recipe := &entity.Recipe{
		ID:          in.ID,
		UserID:      in.UserID,
		Name:        in.Name,
		Servings:    in.Servings,
		Ingredients: ingredients,
	}
	if err := recipe.Validate(); err != nil {
		return nil, err
	}
	return recipe, nil
}

// CreateRecipeUseCase creates a new user recipe.
type CreateRecipeUseCase struct {
	repo repository.RecipeRepository
}

// NewCreateRecipeUseCase constructs a CreateRecipeUseCase.
func NewCreateRecipeUseCase(repo repository.RecipeRepository) *CreateRecipeUseCase {
	return &CreateRecipeUseCase{repo: repo}
}

// Execute validates and stores a new recipe.
func (uc *CreateRecipeUseCase) Execute(ctx context.Context, in SaveRecipeInput) (*entity.Recipe, error) {
	recipe, err := buildValidatedRecipe(in)
	if err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, recipe); err != nil {
		return nil, err
	}
	return recipe, nil
}

// ListRecipesUseCase lists all recipes owned by the authenticated user.
type ListRecipesUseCase struct {
	repo repository.RecipeRepository
}

// NewListRecipesUseCase constructs a ListRecipesUseCase.
func NewListRecipesUseCase(repo repository.RecipeRepository) *ListRecipesUseCase {
	return &ListRecipesUseCase{repo: repo}
}

// Execute returns the user's recipes.
func (uc *ListRecipesUseCase) Execute(ctx context.Context, userID uuid.UUID) ([]entity.Recipe, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	return uc.repo.ListByUser(ctx, userID)
}

// GetRecipeUseCase retrieves a single recipe scoped to the authenticated user.
type GetRecipeUseCase struct {
	repo repository.RecipeRepository
}

// NewGetRecipeUseCase constructs a GetRecipeUseCase.
func NewGetRecipeUseCase(repo repository.RecipeRepository) *GetRecipeUseCase {
	return &GetRecipeUseCase{repo: repo}
}

// Execute loads the recipe by ID and UserID.
func (uc *GetRecipeUseCase) Execute(ctx context.Context, userID, recipeID uuid.UUID) (*entity.Recipe, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if recipeID == uuid.Nil {
		return nil, domain.NewValidationError("recipe id is required")
	}
	return uc.repo.GetByIDAndUser(ctx, recipeID, userID)
}

// UpdateRecipeUseCase updates a user-owned recipe.
type UpdateRecipeUseCase struct {
	repo repository.RecipeRepository
}

// NewUpdateRecipeUseCase constructs an UpdateRecipeUseCase.
func NewUpdateRecipeUseCase(repo repository.RecipeRepository) *UpdateRecipeUseCase {
	return &UpdateRecipeUseCase{repo: repo}
}

// Execute validates and updates an existing recipe owned by in.UserID.
func (uc *UpdateRecipeUseCase) Execute(ctx context.Context, in SaveRecipeInput) (*entity.Recipe, error) {
	if in.ID == uuid.Nil {
		return nil, domain.NewValidationError("recipe id is required")
	}
	recipe, err := buildValidatedRecipe(in)
	if err != nil {
		return nil, err
	}
	if err := uc.repo.Update(ctx, recipe); err != nil {
		return nil, err
	}
	return recipe, nil
}

// DeleteRecipeUseCase deletes a user-owned recipe.
type DeleteRecipeUseCase struct {
	repo repository.RecipeRepository
}

// NewDeleteRecipeUseCase constructs a DeleteRecipeUseCase.
func NewDeleteRecipeUseCase(repo repository.RecipeRepository) *DeleteRecipeUseCase {
	return &DeleteRecipeUseCase{repo: repo}
}

// Execute deletes the recipe by ID and UserID.
func (uc *DeleteRecipeUseCase) Execute(ctx context.Context, userID, recipeID uuid.UUID) error {
	if userID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	if recipeID == uuid.Nil {
		return domain.NewValidationError("recipe id is required")
	}
	return uc.repo.DeleteByIDAndUser(ctx, recipeID, userID)
}

// LogRecipeInput holds parameters for logging servings of a saved recipe into meal_logs.
type LogRecipeInput struct {
	UserID        uuid.UUID
	RecipeID      uuid.UUID
	MealType      entity.MealType
	ServingsEaten float64
	LoggedAt      *time.Time
}

// LogRecipeUseCase scales a saved recipe by servings_eaten and logs it into meal_logs.
type LogRecipeUseCase struct {
	recipes repository.RecipeRepository
	meals   repository.MealLogRepository
}

// NewLogRecipeUseCase constructs a LogRecipeUseCase.
func NewLogRecipeUseCase(recipes repository.RecipeRepository, meals repository.MealLogRepository) *LogRecipeUseCase {
	return &LogRecipeUseCase{recipes: recipes, meals: meals}
}

// Execute loads the user's recipe, scales its macros by ServingsEaten, and creates a MealLog.
func (uc *LogRecipeUseCase) Execute(ctx context.Context, in LogRecipeInput) (*entity.MealLog, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if in.RecipeID == uuid.Nil {
		return nil, domain.NewValidationError("recipe id is required")
	}
	if !in.MealType.Valid() {
		return nil, domain.NewValidationError("meal_type must be breakfast, lunch, dinner, or snack")
	}
	if math.IsNaN(in.ServingsEaten) || math.IsInf(in.ServingsEaten, 0) ||
		in.ServingsEaten <= 0 || in.ServingsEaten > entity.MaxRecipeServingsEaten {
		return nil, domain.NewValidationError("servings_eaten must be greater than 0 and at most 50")
	}

	recipe, err := uc.recipes.GetByIDAndUser(ctx, in.RecipeID, in.UserID)
	if err != nil {
		return nil, err
	}

	scaled := recipe.ScaleForServings(in.ServingsEaten)
	loggedAt := time.Now().UTC()
	if in.LoggedAt != nil && !in.LoggedAt.IsZero() {
		loggedAt = in.LoggedAt.UTC()
	}

	note := fmt.Sprintf("Receta (%g porción/es)", in.ServingsEaten)
	entry := &entity.MealLog{
		UserID:   in.UserID,
		MealType: in.MealType,
		Name:     recipe.Name,
		Source:   entity.MealSourceManual,
		Calories: scaled.Kcal,
		ProteinG: scaled.ProteinG,
		CarbsG:   scaled.CarbsG,
		FatsG:    scaled.FatG,
		Notes:    &note,
		LoggedAt: loggedAt,
	}
	if err := entry.Validate(); err != nil {
		return nil, err
	}
	if err := uc.meals.Create(ctx, entry); err != nil {
		return nil, err
	}
	return entry, nil
}
