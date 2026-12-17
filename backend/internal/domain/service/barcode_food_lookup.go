package service

import (
	"context"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// BarcodeFoodLookup resolves normalized nutritional data for a validated barcode.
type BarcodeFoodLookup interface {
	LookupByBarcode(ctx context.Context, code string) (*entity.BarcodeFood, error)
}
