package entity

import (
	"fmt"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

const (
	MaxMealSchedulesPerUser = 8
	MaxMealScheduleLabelLen = 60
)

// MealSchedule represents a user's scheduled meal reminder.
type MealSchedule struct {
	ID            uuid.UUID
	UserID        uuid.UUID
	MealType      MealType
	Label         string
	ScheduledTime string // HH:MM (24-hour)
	Enabled       bool
	CreatedAt     time.Time
	UpdatedAt     time.Time
}

// Validate enforces domain invariants on MealSchedule.
func (s *MealSchedule) Validate() error {
	if s.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if !s.MealType.Valid() {
		return domain.NewValidationError("meal_type must be breakfast, lunch, dinner, or snack")
	}
	trimmedLabel := strings.TrimSpace(s.Label)
	if trimmedLabel == "" {
		return domain.NewValidationError("label is required")
	}
	if utf8.RuneCountInString(trimmedLabel) > MaxMealScheduleLabelLen {
		return domain.NewValidationError("label must be 60 characters or fewer")
	}
	s.Label = trimmedLabel

	trimmedTime := strings.TrimSpace(s.ScheduledTime)
	if !isValidHHMM(trimmedTime) {
		return domain.NewValidationError("scheduled_time must be in HH:MM 24-hour format")
	}
	s.ScheduledTime = trimmedTime
	return nil
}

func isValidHHMM(value string) bool {
	if len(value) != 5 || value[2] != ':' {
		return false
	}
	var hour, minute int
	n, err := fmt.Sscanf(value, "%02d:%02d", &hour, &minute)
	if err != nil || n != 2 {
		return false
	}
	if value[0] < '0' || value[0] > '9' || value[1] < '0' || value[1] > '9' ||
		value[3] < '0' || value[3] > '9' || value[4] < '0' || value[4] > '9' {
		return false
	}
	return hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59
}
