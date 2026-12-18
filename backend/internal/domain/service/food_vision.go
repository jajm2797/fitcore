package service

import (
	"context"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// FoodVisionEstimator defines the AI gateway port for estimating meal nutrition from an image.
type FoodVisionEstimator interface {
	EstimateFromImage(ctx context.Context, mimeType string, imageBytes []byte, hint string) (*entity.MealEstimate, error)
}

// NutritionLabelOCREstimator defines the AI gateway port for extracting nutrition facts from a label photo.
type NutritionLabelOCREstimator interface {
	ExtractNutritionLabel(ctx context.Context, mimeType string, imageBytes []byte) (*entity.NutritionLabelOCR, error)
}

// FoodTextParser defines the AI gateway port for parsing natural-language meal descriptions into food items.
type FoodTextParser interface {
	ParseMealText(ctx context.Context, text string) ([]entity.ParsedFoodItem, error)
}
