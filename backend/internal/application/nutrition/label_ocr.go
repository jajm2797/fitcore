package nutrition

import (
	"context"
	"strings"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// ExtractNutritionLabelUseCase extracts normalized per-100g macros from a nutrition label photo.
type ExtractNutritionLabelUseCase struct {
	ocr service.NutritionLabelOCREstimator
}

// NewExtractNutritionLabelUseCase constructs an ExtractNutritionLabelUseCase.
func NewExtractNutritionLabelUseCase(ocr service.NutritionLabelOCREstimator) *ExtractNutritionLabelUseCase {
	return &ExtractNutritionLabelUseCase{ocr: ocr}
}

// Execute validates inputs and delegates label OCR extraction to the AI gateway.
func (uc *ExtractNutritionLabelUseCase) Execute(
	ctx context.Context,
	mimeType string,
	imageBytes []byte,
) (*entity.NutritionLabelOCR, error) {
	if uc.ocr == nil {
		return nil, domain.ErrAIServiceUnavailable
	}
	if strings.TrimSpace(mimeType) == "" {
		return nil, domain.NewValidationError("image mime type is required")
	}
	if len(imageBytes) == 0 {
		return nil, domain.NewValidationError("image is required")
	}
	return uc.ocr.ExtractNutritionLabel(ctx, mimeType, imageBytes)
}
