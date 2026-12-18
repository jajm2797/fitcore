package model

import (
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// RecipeModel maps the recipes table.
type RecipeModel struct {
	Base
	UserID      uuid.UUID               `gorm:"type:uuid;not null;index"`
	Name        string                  `gorm:"type:varchar(160);not null"`
	Servings    float64                 `gorm:"type:numeric(6,2);not null"`
	Ingredients []RecipeIngredientModel `gorm:"foreignKey:RecipeID;constraint:OnDelete:CASCADE"`
}

func (RecipeModel) TableName() string { return "recipes" }

// RecipeIngredientModel maps the recipe_ingredients table.
type RecipeIngredientModel struct {
	PrimaryKey
	RecipeID  uuid.UUID `gorm:"type:uuid;not null;index"`
	Name      string    `gorm:"type:varchar(160);not null"`
	Grams     float64   `gorm:"type:numeric(7,2);not null"`
	Kcal      float64   `gorm:"type:numeric(7,2);not null"`
	ProteinG  float64   `gorm:"type:numeric(6,2);not null"`
	CarbsG    float64   `gorm:"type:numeric(6,2);not null"`
	FatG      float64   `gorm:"type:numeric(6,2);not null"`
	SortOrder int       `gorm:"type:integer;not null;default:0"`
}

func (RecipeIngredientModel) TableName() string { return "recipe_ingredients" }

// ToDomain converts RecipeModel into a pure domain entity.
func (m RecipeModel) ToDomain() entity.Recipe {
	ingredients := make([]entity.RecipeIngredient, 0, len(m.Ingredients))
	for _, ing := range m.Ingredients {
		ingredients = append(ingredients, entity.RecipeIngredient{
			ID:        ing.ID,
			RecipeID:  ing.RecipeID,
			Name:      ing.Name,
			Grams:     ing.Grams,
			Kcal:      ing.Kcal,
			ProteinG:  ing.ProteinG,
			CarbsG:    ing.CarbsG,
			FatG:      ing.FatG,
			SortOrder: ing.SortOrder,
		})
	}
	return entity.Recipe{
		ID:          m.ID,
		UserID:      m.UserID,
		Name:        m.Name,
		Servings:    m.Servings,
		Ingredients: ingredients,
		CreatedAt:   m.CreatedAt,
		UpdatedAt:   m.UpdatedAt,
	}
}

// RecipeFromDomain converts a domain Recipe into a GORM persistence model.
func RecipeFromDomain(r *entity.Recipe) RecipeModel {
	ingredients := make([]RecipeIngredientModel, 0, len(r.Ingredients))
	for idx, ing := range r.Ingredients {
		ingredients = append(ingredients, RecipeIngredientModel{
			PrimaryKey: PrimaryKey{ID: ing.ID},
			RecipeID:   r.ID,
			Name:       ing.Name,
			Grams:      ing.Grams,
			Kcal:       ing.Kcal,
			ProteinG:   ing.ProteinG,
			CarbsG:     ing.CarbsG,
			FatG:       ing.FatG,
			SortOrder:  idx,
		})
	}
	return RecipeModel{
		Base: Base{
			PrimaryKey: PrimaryKey{ID: r.ID},
			CreatedAt:  r.CreatedAt,
			UpdatedAt:  r.UpdatedAt,
		},
		UserID:      r.UserID,
		Name:        r.Name,
		Servings:    r.Servings,
		Ingredients: ingredients,
	}
}
