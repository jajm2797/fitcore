package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// FoodModel maps the foods table.
type FoodModel struct {
	PrimaryKey
	UserID          *uuid.UUID `gorm:"type:uuid;index:idx_foods_user_name,priority:1"`
	Name            string     `gorm:"type:varchar(160);not null;index:idx_foods_user_name,priority:2"`
	Brand           *string    `gorm:"type:varchar(120)"`
	CaloriesPer100g float64    `gorm:"column:calories_per_100g;type:numeric(7,2);not null"`
	ProteinPer100g  float64    `gorm:"column:protein_per_100g;type:numeric(6,2);not null"`
	CarbsPer100g    float64    `gorm:"column:carbs_per_100g;type:numeric(6,2);not null"`
	FatPer100g      float64    `gorm:"column:fat_per_100g;type:numeric(6,2);not null"`
	IsFavorite      bool       `gorm:"not null;default:false"`
	Source          string     `gorm:"type:varchar(24);not null"`
	CreatedAt       time.Time  `gorm:"not null"`
}

func (FoodModel) TableName() string { return "foods" }

// ToDomain converts FoodModel into a pure domain entity.
func (m FoodModel) ToDomain() *entity.Food {
	return &entity.Food{
		ID:              m.ID,
		UserID:          m.UserID,
		Name:            m.Name,
		Brand:           m.Brand,
		CaloriesPer100g: m.CaloriesPer100g,
		ProteinPer100g:  m.ProteinPer100g,
		CarbsPer100g:    m.CarbsPer100g,
		FatPer100g:      m.FatPer100g,
		IsFavorite:      m.IsFavorite,
		Source:          entity.FoodSource(m.Source),
		CreatedAt:       m.CreatedAt,
	}
}

// FoodFromDomain converts a domain Food into a GORM persistence model.
func FoodFromDomain(f *entity.Food) FoodModel {
	return FoodModel{
		PrimaryKey:      PrimaryKey{ID: f.ID},
		UserID:          f.UserID,
		Name:            f.Name,
		Brand:           f.Brand,
		CaloriesPer100g: f.CaloriesPer100g,
		ProteinPer100g:  f.ProteinPer100g,
		CarbsPer100g:    f.CarbsPer100g,
		FatPer100g:      f.FatPer100g,
		IsFavorite:      f.IsFavorite,
		Source:          string(f.Source),
		CreatedAt:       f.CreatedAt,
	}
}

// FavoriteMealModel maps the favorite_meals table.
type FavoriteMealModel struct {
	PrimaryKey
	UserID    uuid.UUID `gorm:"type:uuid;not null;index:idx_favorite_meals_user_created_at,priority:1"`
	MealType  string    `gorm:"type:varchar(24);not null"`
	Name      string    `gorm:"type:varchar(160);not null"`
	Calories  float64   `gorm:"type:numeric(7,2);not null"`
	ProteinG  float64   `gorm:"type:numeric(6,2);not null"`
	CarbsG    float64   `gorm:"type:numeric(6,2);not null"`
	FatsG     float64   `gorm:"type:numeric(6,2);not null"`
	CreatedAt time.Time `gorm:"not null;index:idx_favorite_meals_user_created_at,priority:2,sort:desc"`
}

func (FavoriteMealModel) TableName() string { return "favorite_meals" }

// ToDomain converts FavoriteMealModel into a pure domain entity.
func (m FavoriteMealModel) ToDomain() *entity.FavoriteMeal {
	return &entity.FavoriteMeal{
		ID:        m.ID,
		UserID:    m.UserID,
		MealType:  entity.MealType(m.MealType),
		Name:      m.Name,
		Calories:  m.Calories,
		ProteinG:  m.ProteinG,
		CarbsG:    m.CarbsG,
		FatsG:     m.FatsG,
		CreatedAt: m.CreatedAt,
	}
}

// FavoriteMealFromDomain converts a domain FavoriteMeal into a GORM persistence model.
func FavoriteMealFromDomain(f *entity.FavoriteMeal) FavoriteMealModel {
	return FavoriteMealModel{
		PrimaryKey: PrimaryKey{ID: f.ID},
		UserID:     f.UserID,
		MealType:   string(f.MealType),
		Name:       f.Name,
		Calories:   f.Calories,
		ProteinG:   f.ProteinG,
		CarbsG:     f.CarbsG,
		FatsG:      f.FatsG,
		CreatedAt:  f.CreatedAt,
	}
}
