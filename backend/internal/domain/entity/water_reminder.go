package entity

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

const (
	DefaultWaterReminderStartMinute     = 8 * 60  // 08:00
	DefaultWaterReminderEndMinute       = 21 * 60 // 21:00
	DefaultWaterReminderIntervalMinutes = 60
)

// WaterReminder represents a user's hydration reminder window and cadence.
type WaterReminder struct {
	ID              uuid.UUID
	UserID          uuid.UUID
	StartMinute     int
	EndMinute       int
	IntervalMinutes int
	IsEnabled       bool
	UpdatedAt       time.Time
}

// DefaultWaterReminder returns the default reminder settings for a user.
func DefaultWaterReminder(userID uuid.UUID) WaterReminder {
	return WaterReminder{
		UserID:          userID,
		StartMinute:     DefaultWaterReminderStartMinute,
		EndMinute:       DefaultWaterReminderEndMinute,
		IntervalMinutes: DefaultWaterReminderIntervalMinutes,
		IsEnabled:       false,
	}
}

// Validate enforces domain invariants on WaterReminder.
func (w *WaterReminder) Validate() error {
	if w.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if w.StartMinute < 0 || w.StartMinute >= 1440 {
		return domain.NewValidationError("start_minute must be between 0 and 1439")
	}
	if w.EndMinute <= 0 || w.EndMinute > 1440 || w.EndMinute <= w.StartMinute {
		return domain.NewValidationError("end_minute must be greater than start_minute and at most 1440")
	}
	switch w.IntervalMinutes {
	case 30, 45, 60, 90, 120, 180:
	default:
		return domain.NewValidationError("interval_minutes must be one of 30, 45, 60, 90, 120, or 180")
	}
	return nil
}
