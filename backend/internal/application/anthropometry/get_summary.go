package anthropometry

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// GetBiometricSummaryUseCase retrieves the current biometric profile, latest weight, and live metabolic targets.
type GetBiometricSummaryUseCase struct {
	biometrics repository.BiometricsRepository
	weights    repository.WeightLogRepository
	calculator MetabolicService
	now        func() time.Time
}

// NewGetBiometricSummaryUseCase constructs a GetBiometricSummaryUseCase.
func NewGetBiometricSummaryUseCase(
	biometrics repository.BiometricsRepository,
	weights repository.WeightLogRepository,
	calculator MetabolicService,
) *GetBiometricSummaryUseCase {
	return &GetBiometricSummaryUseCase{
		biometrics: biometrics,
		weights:    weights,
		calculator: calculator,
		now:        func() time.Time { return time.Now().UTC() },
	}
}

// Execute returns the user's BiometricSummary or domain.ErrBiometricsNotFound / domain.ErrWeightLogNotFound.
func (uc *GetBiometricSummaryUseCase) Execute(ctx context.Context, userID uuid.UUID) (*BiometricSummary, error) {
	profile, err := uc.biometrics.FindByUserID(ctx, userID)
	if err != nil {
		return nil, fmt.Errorf("find biometrics: %w", err)
	}
	latestWeight, err := uc.weights.FindLatestByUserID(ctx, userID)
	if err != nil {
		return nil, fmt.Errorf("find latest weight: %w", err)
	}
	metrics, err := uc.calculator.CalculateAll(*profile, latestWeight.WeightKg, uc.now())
	if err != nil {
		return nil, fmt.Errorf("calculate metabolic metrics: %w", err)
	}
	return &BiometricSummary{
		Profile:      profile,
		LatestWeight: latestWeight,
		Metrics:      metrics,
	}, nil
}
