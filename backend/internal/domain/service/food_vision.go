package service

import (
	"context"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// FoodVisionEstimator defines the AI gateway port for estimating meal nutrition from an image.
type FoodVisionEstimator interface {
	EstimateFromImage(ctx context.Context, mimeType string, imageBytes []byte, hint string) (*entity.MealEstimate, error)
}
