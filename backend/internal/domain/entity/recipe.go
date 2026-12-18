package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

const (
	MaxRecipeNameRunes       = 160
	MaxRecipeIngredients     = 50
	MaxRecipeServings        = 100.0
	MaxRecipeServingsEaten   = 50.0
)

// RecipeMacros holds aggregated or scaled macro totals for a recipe.
type RecipeMacros struct {
	Kcal     float64
	ProteinG float64
	CarbsG   float64
	FatG     float64
}

// RecipeIngredient represents a single ingredient line inside a Recipe.
type RecipeIngredient struct {
	ID        uuid.UUID
	RecipeID  uuid.UUID
	Name      string
	Grams     float64
	Kcal      float64
	ProteinG  float64
	CarbsG    float64
	FatG      float64
	SortOrder int
}

// Validate enforces domain invariants on RecipeIngredient.
func (i *RecipeIngredient) Validate() error {
	trimmed := strings.TrimSpace(i.Name)
	if trimmed == "" {
		return domain.NewValidationError("ingredient name is required")
	}
	if utf8.RuneCountInString(trimmed) > MaxRecipeNameRunes {
		return domain.NewValidationError("ingredient name must be 160 characters or fewer")
	}
	i.Name = trimmed

	if !inRange(i.Grams, 0, 10000) {
		return domain.NewValidationError("ingredient grams must be between 0 and 10000")
	}
	if !inRange(i.Kcal, 0, MaxCalories) {
		return domain.NewValidationError("ingredient kcal must be between 0 and 10000")
	}
	if !inRange(i.ProteinG, 0, MaxProteinG) {
		return domain.NewValidationError("ingredient protein_g must be between 0 and 500")
	}
	if !inRange(i.CarbsG, 0, MaxCarbsG) {
		return domain.NewValidationError("ingredient carbs_g must be between 0 and 1000")
	}
	if !inRange(i.FatG, 0, MaxFatsG) {
		return domain.NewValidationError("ingredient fat_g must be between 0 and 500")
	}
	return nil
}

// Recipe represents a user-defined multi-ingredient meal with serving size calculation.
type Recipe struct {
	ID          uuid.UUID
	UserID      uuid.UUID
	Name        string
	Servings    float64
	Ingredients []RecipeIngredient
	CreatedAt   time.Time
	UpdatedAt   time.Time
}

// Validate enforces domain invariants on Recipe and its ingredients.
func (r *Recipe) Validate() error {
	if r.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	trimmed := strings.TrimSpace(r.Name)
	if trimmed == "" {
		return domain.NewValidationError("recipe name is required")
	}
	if utf8.RuneCountInString(trimmed) > MaxRecipeNameRunes {
		return domain.NewValidationError("recipe name must be 160 characters or fewer")
	}
	r.Name = trimmed

	if math.IsNaN(r.Servings) || math.IsInf(r.Servings, 0) || r.Servings <= 0 || r.Servings > MaxRecipeServings {
		return domain.NewValidationError("servings must be greater than 0 and at most 100")
	}
	if len(r.Ingredients) == 0 {
		return domain.NewValidationError("recipe must include at least one ingredient")
	}
	if len(r.Ingredients) > MaxRecipeIngredients {
		return domain.NewValidationError("recipe can include at most 50 ingredients")
	}
	for idx := range r.Ingredients {
		r.Ingredients[idx].SortOrder = idx
		if err := r.Ingredients[idx].Validate(); err != nil {
			return err
		}
	}
	return nil
}

// TotalMacros sums all ingredient macros for the entire recipe.
func (r *Recipe) TotalMacros() RecipeMacros {
	var total RecipeMacros
	for _, ing := range r.Ingredients {
		total.Kcal += ing.Kcal
		total.ProteinG += ing.ProteinG
		total.CarbsG += ing.CarbsG
		total.FatG += ing.FatG
	}
	total.Kcal = roundTwo(total.Kcal)
	total.ProteinG = roundTwo(total.ProteinG)
	total.CarbsG = roundTwo(total.CarbsG)
	total.FatG = roundTwo(total.FatG)
	return total
}

// PerServingMacros divides TotalMacros by Servings, rounded to two decimal places.
func (r *Recipe) PerServingMacros() RecipeMacros {
	return r.ScaleForServings(1.0)
}

// ScaleForServings returns the macros for the given number of servings eaten.
func (r *Recipe) ScaleForServings(servingsEaten float64) RecipeMacros {
	if r.Servings <= 0 || servingsEaten <= 0 {
		return RecipeMacros{}
	}
	total := r.TotalMacros()
	factor := servingsEaten / r.Servings
	return RecipeMacros{
		Kcal:     roundTwo(total.Kcal * factor),
		ProteinG: roundTwo(total.ProteinG * factor),
		CarbsG:   roundTwo(total.CarbsG * factor),
		FatG:     roundTwo(total.FatG * factor),
	}
}

func roundTwo(v float64) float64 {
	return math.Round(v*100) / 100
}
