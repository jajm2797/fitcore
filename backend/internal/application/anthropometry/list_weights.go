package anthropometry

import (
	"context"
	"fmt"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

const (
	DefaultWeightListLimit = 30
	MaxWeightListLimit     = 100
)

// ListWeightLogsUseCase retrieves paginated weight history ordered from newest to oldest.
type ListWeightLogsUseCase struct {
	weights repository.WeightLogRepository
}

// NewListWeightLogsUseCase constructs a ListWeightLogsUseCase.
func NewListWeightLogsUseCase(weights repository.WeightLogRepository) *ListWeightLogsUseCase {
	return &ListWeightLogsUseCase{weights: weights}
}

// Execute returns paginated weight logs for userID along with normalized limit and offset.
func (uc *ListWeightLogsUseCase) Execute(ctx context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, int, int, error) {
	if limit <= 0 {
		limit = DefaultWeightListLimit
	} else if limit > MaxWeightListLimit {
		limit = MaxWeightListLimit
	}
	if offset < 0 {
		offset = 0
	}

	items, err := uc.weights.ListByUserID(ctx, userID, limit, offset)
	if err != nil {
		return nil, 0, 0, fmt.Errorf("list weight logs: %w", err)
	}
	return items, limit, offset, nil
}
