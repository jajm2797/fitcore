// Package anthropometry orchestrates biometric profile and weight tracking use cases.
package anthropometry

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// MetabolicService defines the pure metabolic computation port consumed by anthropometry use cases.
type MetabolicService interface {
	CalculateAll(profile entity.UserBiometrics, weightKg float64, refTime time.Time) (*entity.MetabolicMetrics, error)
}

// BiometricSummary bundles a user's biometric profile with their latest weight and derived metrics.
type BiometricSummary struct {
	Profile      *entity.UserBiometrics
	LatestWeight *entity.WeightLog
	Metrics      *entity.MetabolicMetrics
}

// UpsertProfileInput holds validated input fields for creating or updating a user's biometric profile.
type UpsertProfileInput struct {
	UserID          uuid.UUID
	BirthDate       time.Time
	BiologicalSex   entity.BiologicalSex
	HeightCm        float64
	ActivityLevel   entity.ActivityLevel
	GoalType        entity.GoalType
	InitialWeightKg *float64
	BodyFatPct      *float64
	WaistCm         *float64
}

// UpsertBiometricProfileUseCase creates or updates a user's biometric profile and optional initial weight log.
type UpsertBiometricProfileUseCase struct {
	biometrics repository.BiometricsRepository
	weights    repository.WeightLogRepository
	calculator MetabolicService
	now        func() time.Time
}

// NewUpsertBiometricProfileUseCase constructs an UpsertBiometricProfileUseCase.
func NewUpsertBiometricProfileUseCase(
	biometrics repository.BiometricsRepository,
	weights repository.WeightLogRepository,
	calculator MetabolicService,
) *UpsertBiometricProfileUseCase {
	return &UpsertBiometricProfileUseCase{
		biometrics: biometrics,
		weights:    weights,
		calculator: calculator,
		now:        func() time.Time { return time.Now().UTC() },
	}
}

// Execute validates and persists the biometric profile, optionally logs an initial weight, and returns the current summary.
func (uc *UpsertBiometricProfileUseCase) Execute(ctx context.Context, in UpsertProfileInput) (*BiometricSummary, error) {
	now := uc.now()
	profile := &entity.UserBiometrics{
		UserID:        in.UserID,
		BirthDate:     in.BirthDate.UTC(),
		BiologicalSex: in.BiologicalSex,
		HeightCm:      in.HeightCm,
		ActivityLevel: in.ActivityLevel,
		GoalType:      in.GoalType,
		UpdatedAt:     now,
	}
	if err := profile.Validate(now); err != nil {
		return nil, err
	}

	var newWeight *entity.WeightLog
	if in.InitialWeightKg != nil {
		newWeight = &entity.WeightLog{
			UserID:     in.UserID,
			WeightKg:   *in.InitialWeightKg,
			BodyFatPct: in.BodyFatPct,
			WaistCm:    in.WaistCm,
			RecordedAt: now,
			CreatedAt:  now,
		}
		if err := newWeight.Validate(); err != nil {
			return nil, err
		}
	}

	if err := uc.biometrics.Upsert(ctx, profile); err != nil {
		return nil, fmt.Errorf("upsert biometrics: %w", err)
	}

	var latestWeight *entity.WeightLog
	if newWeight != nil {
		if err := uc.weights.Create(ctx, newWeight); err != nil {
			return nil, fmt.Errorf("create initial weight log: %w", err)
		}
		latestWeight = newWeight
	} else {
		w, err := uc.weights.FindLatestByUserID(ctx, in.UserID)
		if err != nil && !errors.Is(err, domain.ErrWeightLogNotFound) {
			return nil, fmt.Errorf("find latest weight: %w", err)
		}
		latestWeight = w
	}

	summary := &BiometricSummary{
		Profile:      profile,
		LatestWeight: latestWeight,
	}
	if latestWeight != nil {
		metrics, err := uc.calculator.CalculateAll(*profile, latestWeight.WeightKg, now)
		if err != nil {
			return nil, fmt.Errorf("calculate metabolic metrics: %w", err)
		}
		summary.Metrics = metrics
	}
	return summary, nil
}
