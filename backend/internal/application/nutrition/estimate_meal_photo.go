package nutrition

import (
	"context"
	"strings"
	"unicode/utf8"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// EstimateMealPhotoUseCase validates image/hint inputs and delegates estimation to FoodVisionEstimator.
type EstimateMealPhotoUseCase struct {
	estimator service.FoodVisionEstimator
}

// NewEstimateMealPhotoUseCase constructs an EstimateMealPhotoUseCase.
func NewEstimateMealPhotoUseCase(estimator service.FoodVisionEstimator) *EstimateMealPhotoUseCase {
	return &EstimateMealPhotoUseCase{estimator: estimator}
}

// Execute estimates meal calories and macros from an image without persisting it.
func (uc *EstimateMealPhotoUseCase) Execute(
	ctx context.Context,
	mimeType string,
	imageBytes []byte,
	hint string,
) (*entity.MealEstimate, error) {
	if len(imageBytes) == 0 {
		return nil, domain.NewValidationError("image is required")
	}
	trimmedHint := strings.TrimSpace(hint)
	if utf8.RuneCountInString(trimmedHint) > entity.MaxVisionHintRunes {
		return nil, domain.NewValidationError("hint must be 200 characters or fewer")
	}
	if uc.estimator == nil {
		return nil, domain.ErrAIServiceUnavailable
	}
	return uc.estimator.EstimateFromImage(ctx, mimeType, imageBytes, trimmedHint)
}
