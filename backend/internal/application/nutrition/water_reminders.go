package nutrition

import (
	"context"
	"errors"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// GetWaterReminderUseCase retrieves a user's water reminder preferences or defaults.
type GetWaterReminderUseCase struct {
	repo repository.WaterReminderRepository
}

// NewGetWaterReminderUseCase constructs a GetWaterReminderUseCase.
func NewGetWaterReminderUseCase(repo repository.WaterReminderRepository) *GetWaterReminderUseCase {
	return &GetWaterReminderUseCase{repo: repo}
}

// Execute returns the user's water reminder settings, or default settings if not yet configured.
func (uc *GetWaterReminderUseCase) Execute(ctx context.Context, userID uuid.UUID) (*entity.WaterReminder, error) {
	if userID == uuid.Nil {
		return nil, domain.NewValidationError("user_id is required")
	}
	reminder, err := uc.repo.FindByUserID(ctx, userID)
	if errors.Is(err, domain.ErrWaterReminderNotFound) {
		def := entity.DefaultWaterReminder(userID)
		return &def, nil
	}
	if err != nil {
		return nil, err
	}
	return reminder, nil
}

// UpsertWaterReminderInput carries parameters for updating hydration reminder settings.
type UpsertWaterReminderInput struct {
	UserID          uuid.UUID
	StartMinute     int
	EndMinute       int
	IntervalMinutes int
	IsEnabled       bool
}

// UpsertWaterReminderUseCase validates and upserts a user's water reminder preferences.
type UpsertWaterReminderUseCase struct {
	repo repository.WaterReminderRepository
}

// NewUpsertWaterReminderUseCase constructs an UpsertWaterReminderUseCase.
func NewUpsertWaterReminderUseCase(repo repository.WaterReminderRepository) *UpsertWaterReminderUseCase {
	return &UpsertWaterReminderUseCase{repo: repo}
}

// Execute validates and persists the user's water reminder preferences.
func (uc *UpsertWaterReminderUseCase) Execute(ctx context.Context, in UpsertWaterReminderInput) (*entity.WaterReminder, error) {
	reminder := &entity.WaterReminder{
		UserID:          in.UserID,
		StartMinute:     in.StartMinute,
		EndMinute:       in.EndMinute,
		IntervalMinutes: in.IntervalMinutes,
		IsEnabled:       in.IsEnabled,
	}
	if err := reminder.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Upsert(ctx, reminder); err != nil {
		return nil, err
	}
	return reminder, nil
}
