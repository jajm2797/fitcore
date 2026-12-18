package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// FoodSource indicates whether a food item belongs to the global catalog or is user-created.
type FoodSource string

const (
	FoodSourceCatalog FoodSource = "catalog"
	FoodSourceCustom  FoodSource = "custom"
)

// Valid reports whether s is a supported food source.
func (s FoodSource) Valid() bool {
	return s == FoodSourceCatalog || s == FoodSourceCustom
}

const (
	MaxFoodNameRunes  = 160
	MaxFoodBrandRunes = 120

	MaxCaloriesPer100g = 1000.0
	MaxMacroPer100g    = 100.0

	MinPortionGrams = 0.0
	MaxPortionGrams = 5000.0

	MinBarcodeDigits = 8
	MaxBarcodeDigits = 14
)

// BarcodeFood represents normalized nutritional data resolved from a barcode lookup.
type BarcodeFood struct {
	Barcode         string
	Name            string
	Brand           *string
	KcalPer100g     float64
	ProteinGPer100g float64
	CarbsGPer100g   float64
	FatGPer100g     float64
	ServingSize     *string
	Incomplete      bool
}

// NutritionLabelOCR represents normalized per-100g nutrition facts extracted from a label photo.
type NutritionLabelOCR struct {
	KcalPer100g     float64
	ProteinGPer100g float64
	CarbsGPer100g   float64
	FatGPer100g     float64
	ServingSize     *string
	Confidence      string
}

// FrequentFood represents a user's frequently or recently logged food for one-tap logging.
type FrequentFood struct {
	Name         string
	MealType     MealType
	Calories     float64
	ProteinG     float64
	CarbsG       float64
	FatsG        float64
	ServingLabel *string
	LastGrams    *float64
	LogCount     int
	LastLoggedAt time.Time
}

// ValidateBarcode validates that a barcode consists strictly of 8 to 14 ASCII digits.
func ValidateBarcode(code string) (string, error) {
	trimmed := strings.TrimSpace(code)
	if len(trimmed) < MinBarcodeDigits || len(trimmed) > MaxBarcodeDigits {
		return "", domain.NewValidationError("barcode must be 8 to 14 digits")
	}
	for i := 0; i < len(trimmed); i++ {
		if trimmed[i] < '0' || trimmed[i] > '9' {
			return "", domain.NewValidationError("barcode must contain digits only")
		}
	}
	return trimmed, nil
}

// Food represents a catalog or custom food item with nutritional values per 100g.
type Food struct {
	ID              uuid.UUID
	UserID          *uuid.UUID
	Name            string
	Brand           *string
	CaloriesPer100g float64
	ProteinPer100g  float64
	CarbsPer100g    float64
	FatPer100g      float64
	IsFavorite      bool
	Source          FoodSource
	CreatedAt       time.Time
}

// FoodPortionMacros holds the proportional nutritional values for a specific gram amount.
type FoodPortionMacros struct {
	Grams    float64
	Calories float64
	ProteinG float64
	CarbsG   float64
	FatsG    float64
}

// Validate enforces domain invariants on Food.
func (f *Food) Validate() error {
	if !f.Source.Valid() {
		return domain.NewValidationError("source must be catalog or custom")
	}
	if f.Source == FoodSourceCustom && (f.UserID == nil || *f.UserID == uuid.Nil) {
		return domain.NewValidationError("user_id is required for custom foods")
	}

	trimmedName := strings.TrimSpace(f.Name)
	if trimmedName == "" {
		return domain.NewValidationError("name is required")
	}
	if utf8.RuneCountInString(trimmedName) > MaxFoodNameRunes {
		return domain.NewValidationError("name must be 160 characters or fewer")
	}
	f.Name = trimmedName

	if f.Brand != nil {
		trimmedBrand := strings.TrimSpace(*f.Brand)
		if trimmedBrand == "" {
			f.Brand = nil
		} else {
			if utf8.RuneCountInString(trimmedBrand) > MaxFoodBrandRunes {
				return domain.NewValidationError("brand must be 120 characters or fewer")
			}
			f.Brand = &trimmedBrand
		}
	}

	if !inRange(f.CaloriesPer100g, 0, MaxCaloriesPer100g) {
		return domain.NewValidationError("calories_per_100g must be between 0 and 1000")
	}
	if !inRange(f.ProteinPer100g, 0, MaxMacroPer100g) {
		return domain.NewValidationError("protein_per_100g must be between 0 and 100")
	}
	if !inRange(f.CarbsPer100g, 0, MaxMacroPer100g) {
		return domain.NewValidationError("carbs_per_100g must be between 0 and 100")
	}
	if !inRange(f.FatPer100g, 0, MaxMacroPer100g) {
		return domain.NewValidationError("fat_per_100g must be between 0 and 100")
	}
	return nil
}

// CalculateForGrams computes proportional calories and macros for a portion in grams.
func (f Food) CalculateForGrams(grams float64) (FoodPortionMacros, error) {
	if math.IsNaN(grams) || math.IsInf(grams, 0) || grams <= MinPortionGrams || grams > MaxPortionGrams {
		return FoodPortionMacros{}, domain.NewValidationError("grams must be greater than 0 and at most 5000")
	}
	factor := grams / 100.0
	return FoodPortionMacros{
		Grams:    roundTo2Decimals(grams),
		Calories: roundTo2Decimals(f.CaloriesPer100g * factor),
		ProteinG: roundTo2Decimals(f.ProteinPer100g * factor),
		CarbsG:   roundTo2Decimals(f.CarbsPer100g * factor),
		FatsG:    roundTo2Decimals(f.FatPer100g * factor),
	}, nil
}

// FavoriteMeal represents a saved frequent/favorite meal template for one-tap logging.
type FavoriteMeal struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	MealType  MealType
	Name      string
	Calories  float64
	ProteinG  float64
	CarbsG    float64
	FatsG     float64
	CreatedAt time.Time
}

// Validate enforces domain invariants on FavoriteMeal.
func (f *FavoriteMeal) Validate() error {
	if f.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if !f.MealType.Valid() {
		return domain.NewValidationError("meal_type must be breakfast, lunch, dinner, or snack")
	}
	trimmedName := strings.TrimSpace(f.Name)
	if trimmedName == "" {
		return domain.NewValidationError("name is required")
	}
	if utf8.RuneCountInString(trimmedName) > MaxMealNameRunes {
		return domain.NewValidationError("name must be 160 characters or fewer")
	}
	f.Name = trimmedName

	if !inRange(f.Calories, MinCalories, MaxCalories) {
		return domain.NewValidationError("calories must be between 0 and 10000")
	}
	if !inRange(f.ProteinG, MinProteinG, MaxProteinG) {
		return domain.NewValidationError("protein_g must be between 0 and 500")
	}
	if !inRange(f.CarbsG, MinCarbsG, MaxCarbsG) {
		return domain.NewValidationError("carbs_g must be between 0 and 1000")
	}
	if !inRange(f.FatsG, MinFatsG, MaxFatsG) {
		return domain.NewValidationError("fats_g must be between 0 and 500")
	}
	return nil
}

func roundTo2Decimals(v float64) float64 {
	return math.Round(v*100) / 100
}
