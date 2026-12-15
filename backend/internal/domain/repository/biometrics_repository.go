package repository

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// BiometricsRepository persists user biometric profiles.
// FindByUserID returns domain.ErrBiometricsNotFound when no profile exists.
type BiometricsRepository interface {
	Upsert(ctx context.Context, biometrics *entity.UserBiometrics) error
	FindByUserID(ctx context.Context, userID uuid.UUID) (*entity.UserBiometrics, error)
}

// WeightLogRepository persists historical weight and body-composition logs.
// FindLatestByUserID returns domain.ErrWeightLogNotFound when the user has no logs.
type WeightLogRepository interface {
	Create(ctx context.Context, log *entity.WeightLog) error
	FindLatestByUserID(ctx context.Context, userID uuid.UUID) (*entity.WeightLog, error)
	ListByUserID(ctx context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, error)
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, start, end time.Time) ([]entity.WeightLog, error)
}
