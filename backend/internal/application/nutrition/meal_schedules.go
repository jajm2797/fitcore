package nutrition

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// ListMealSchedulesUseCase lists all meal schedules for the authenticated user.
type ListMealSchedulesUseCase struct {
	repo repository.MealScheduleRepository
}

// NewListMealSchedulesUseCase constructs a ListMealSchedulesUseCase.
func NewListMealSchedulesUseCase(repo repository.MealScheduleRepository) *ListMealSchedulesUseCase {
	return &ListMealSchedulesUseCase{repo: repo}
}

// Execute returns the user's saved meal schedules.
func (uc *ListMealSchedulesUseCase) Execute(ctx context.Context, userID uuid.UUID) ([]entity.MealSchedule, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	return uc.repo.ListByUser(ctx, userID)
}

// MealScheduleItemInput represents a single schedule item in UpsertMealSchedulesInput.
type MealScheduleItemInput struct {
	MealType      entity.MealType
	Label         string
	ScheduledTime string
	Enabled       bool
}

// UpsertMealSchedulesInput holds the full list of schedules to replace for a user.
type UpsertMealSchedulesInput struct {
	UserID    uuid.UUID
	Schedules []MealScheduleItemInput
}

// UpsertMealSchedulesUseCase validates and replaces a user's meal schedules atomically.
type UpsertMealSchedulesUseCase struct {
	repo repository.MealScheduleRepository
}

// NewUpsertMealSchedulesUseCase constructs an UpsertMealSchedulesUseCase.
func NewUpsertMealSchedulesUseCase(repo repository.MealScheduleRepository) *UpsertMealSchedulesUseCase {
	return &UpsertMealSchedulesUseCase{repo: repo}
}

// Execute validates all schedule items, enforces the per-user cap, and persists them.
func (uc *UpsertMealSchedulesUseCase) Execute(
	ctx context.Context,
	in UpsertMealSchedulesInput,
) ([]entity.MealSchedule, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if len(in.Schedules) > entity.MaxMealSchedulesPerUser {
		return nil, domain.NewValidationError("maximum 8 meal schedules allowed per user")
	}

	schedules := make([]entity.MealSchedule, 0, len(in.Schedules))
	for _, item := range in.Schedules {
		s := entity.MealSchedule{
			UserID:        in.UserID,
			MealType:      item.MealType,
			Label:         item.Label,
			ScheduledTime: item.ScheduledTime,
			Enabled:       item.Enabled,
		}
		if err := s.Validate(); err != nil {
			return nil, err
		}
		schedules = append(schedules, s)
	}

	return uc.repo.ReplaceAllForUser(ctx, in.UserID, schedules)
}
