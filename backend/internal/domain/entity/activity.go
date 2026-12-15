package entity

import (
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// ActivityType represents the category of a workout or physical activity session.
type ActivityType string

const (
	ActivityTypeStrength ActivityType = "strength"
	ActivityTypeCardio   ActivityType = "cardio"
	ActivityTypeHIIT     ActivityType = "hiit"
	ActivityTypeWalking  ActivityType = "walking"
	ActivityTypeMobility ActivityType = "mobility"
	ActivityTypeSport    ActivityType = "sport"
)

// Valid reports whether a is a supported activity type.
func (a ActivityType) Valid() bool {
	switch a {
	case ActivityTypeStrength,
		ActivityTypeCardio,
		ActivityTypeHIIT,
		ActivityTypeWalking,
		ActivityTypeMobility,
		ActivityTypeSport:
		return true
	default:
		return false
	}
}

const (
	MaxActivityTitleRunes = 160
	MaxActivityNotesRunes = 500

	MinActivityDurationMinutes = 1
	MaxActivityDurationMinutes = 720
	MinActivityCaloriesBurned  = 0.0
	MaxActivityCaloriesBurned  = 5000.0
)

// ActivityLog represents a logged workout or physical activity session in the domain.
type ActivityLog struct {
	ID              uuid.UUID
	UserID          uuid.UUID
	ActivityType    ActivityType
	Title           string
	DurationMinutes int
	CaloriesBurned  float64
	Notes           *string
	PerformedAt     time.Time
	CreatedAt       time.Time
}

// Validate enforces domain invariants on ActivityLog.
func (a *ActivityLog) Validate() error {
	if a.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if !a.ActivityType.Valid() {
		return domain.NewValidationError("activity_type must be strength, cardio, hiit, walking, mobility, or sport")
	}
	trimmedTitle := strings.TrimSpace(a.Title)
	if trimmedTitle == "" {
		return domain.NewValidationError("title is required")
	}
	if utf8.RuneCountInString(trimmedTitle) > MaxActivityTitleRunes {
		return domain.NewValidationError("title must be 160 characters or fewer")
	}
	a.Title = trimmedTitle

	if a.DurationMinutes < MinActivityDurationMinutes || a.DurationMinutes > MaxActivityDurationMinutes {
		return domain.NewValidationError("duration_minutes must be between 1 and 720")
	}
	if !inRange(a.CaloriesBurned, MinActivityCaloriesBurned, MaxActivityCaloriesBurned) {
		return domain.NewValidationError("calories_burned must be between 0 and 5000")
	}
	if a.Notes != nil {
		trimmedNotes := strings.TrimSpace(*a.Notes)
		if trimmedNotes == "" {
			a.Notes = nil
		} else {
			if utf8.RuneCountInString(trimmedNotes) > MaxActivityNotesRunes {
				return domain.NewValidationError("notes must be 500 characters or fewer")
			}
			a.Notes = &trimmedNotes
		}
	}
	return nil
}

// DailyActivitySummary aggregates workout and activity logs for a single local date.
type DailyActivitySummary struct {
	Date                 string
	TotalCaloriesBurned  float64
	TotalDurationMinutes int
	Activities           []ActivityLog
}
