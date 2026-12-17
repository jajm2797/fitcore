package nutrition

import (
	"context"
	"math"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

// LookupFoodByBarcodeUseCase validates a barcode and resolves normalized food nutrition data.
type LookupFoodByBarcodeUseCase struct {
	lookup service.BarcodeFoodLookup
}

// NewLookupFoodByBarcodeUseCase constructs a LookupFoodByBarcodeUseCase.
func NewLookupFoodByBarcodeUseCase(lookup service.BarcodeFoodLookup) *LookupFoodByBarcodeUseCase {
	return &LookupFoodByBarcodeUseCase{lookup: lookup}
}

// Execute validates the barcode format and queries the configured lookup service.
func (uc *LookupFoodByBarcodeUseCase) Execute(ctx context.Context, code string) (*entity.BarcodeFood, error) {
	normalized, err := entity.ValidateBarcode(code)
	if err != nil {
		return nil, err
	}
	food, err := uc.lookup.LookupByBarcode(ctx, normalized)
	if err != nil {
		return nil, err
	}
	food.KcalPer100g = clampNonNegative(food.KcalPer100g)
	food.ProteinGPer100g = clampNonNegative(food.ProteinGPer100g)
	food.CarbsGPer100g = clampNonNegative(food.CarbsGPer100g)
	food.FatGPer100g = clampNonNegative(food.FatGPer100g)
	return food, nil
}

func clampNonNegative(v float64) float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) || v < 0 {
		return 0
	}
	return math.Round(v*10) / 10
}
