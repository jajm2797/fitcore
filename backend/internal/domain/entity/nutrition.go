package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// MealType represents the daily meal occasion.
type MealType string

const (
	MealTypeBreakfast MealType = "breakfast"
	MealTypeLunch     MealType = "lunch"
	MealTypeDinner    MealType = "dinner"
	MealTypeSnack     MealType = "snack"
)

// Valid reports whether m is a supported meal type.
func (m MealType) Valid() bool {
	switch m {
	case MealTypeBreakfast, MealTypeLunch, MealTypeDinner, MealTypeSnack:
		return true
	default:
		return false
	}
}

// MealSource indicates how a meal entry was created.
type MealSource string

const (
	MealSourceManual  MealSource = "manual"
	MealSourceAIPhoto MealSource = "ai_photo"
)

// Valid reports whether s is a supported meal source.
func (s MealSource) Valid() bool {
	switch s {
	case MealSourceManual, MealSourceAIPhoto:
		return true
	default:
		return false
	}
}

const (
	MaxMealNameRunes   = 160
	MaxMealNotesRunes  = 500
	MaxVisionHintRunes = 200

	MinCalories = 0.0
	MaxCalories = 10000.0
	MinProteinG = 0.0
	MaxProteinG = 500.0
	MinCarbsG   = 0.0
	MaxCarbsG   = 1000.0
	MinFatsG    = 0.0
	MaxFatsG    = 500.0

	MinHydrationMl           = 1
	MaxHydrationMl           = 5000
	MinHydrationTargetMl     = 1500
	MaxHydrationTargetMl     = 5000
	DefaultHydrationTargetMl = 2000
	HydrationMlPerKg         = 35.0
)

// MealLog represents a logged meal entry in the domain.
type MealLog struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	MealType  MealType
	Name      string
	Source    MealSource
	Calories  float64
	ProteinG  float64
	CarbsG    float64
	FatsG     float64
	Notes     *string
	LoggedAt  time.Time
	CreatedAt time.Time
}

// Validate enforces domain invariants on MealLog.
func (m *MealLog) Validate() error {
	if m.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if !m.MealType.Valid() {
		return domain.NewValidationError("meal_type must be breakfast, lunch, dinner, or snack")
	}
	if !m.Source.Valid() {
		return domain.NewValidationError("source must be manual or ai_photo")
	}
	trimmedName := strings.TrimSpace(m.Name)
	if trimmedName == "" {
		return domain.NewValidationError("name is required")
	}
	if utf8.RuneCountInString(trimmedName) > MaxMealNameRunes {
		return domain.NewValidationError("name must be 160 characters or fewer")
	}
	m.Name = trimmedName

	if !inRange(m.Calories, MinCalories, MaxCalories) {
		return domain.NewValidationError("calories must be between 0 and 10000")
	}
	if !inRange(m.ProteinG, MinProteinG, MaxProteinG) {
		return domain.NewValidationError("protein_g must be between 0 and 500")
	}
	if !inRange(m.CarbsG, MinCarbsG, MaxCarbsG) {
		return domain.NewValidationError("carbs_g must be between 0 and 1000")
	}
	if !inRange(m.FatsG, MinFatsG, MaxFatsG) {
		return domain.NewValidationError("fats_g must be between 0 and 500")
	}
	if m.Notes != nil {
		trimmedNotes := strings.TrimSpace(*m.Notes)
		if trimmedNotes == "" {
			m.Notes = nil
		} else {
			if utf8.RuneCountInString(trimmedNotes) > MaxMealNotesRunes {
				return domain.NewValidationError("notes must be 500 characters or fewer")
			}
			m.Notes = &trimmedNotes
		}
	}
	return nil
}

// HydrationLog represents a single water intake entry.
type HydrationLog struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	AmountMl  int
	LoggedAt  time.Time
	CreatedAt time.Time
}

// Validate enforces domain invariants on HydrationLog.
func (h *HydrationLog) Validate() error {
	if h.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if h.AmountMl < MinHydrationMl || h.AmountMl > MaxHydrationMl {
		return domain.NewValidationError("amount_ml must be between 1 and 5000")
	}
	return nil
}

// MealEstimate represents an unpersisted AI-generated nutritional estimate for a meal photo.
type MealEstimate struct {
	Name       string
	Calories   float64
	ProteinG   float64
	CarbsG     float64
	FatsG      float64
	Confidence string
	Notes      string
}

// DailyIntakeSummary aggregates nutrition, hydration, and activity logs for a single local date.
type DailyIntakeSummary struct {
	Date              string
	TotalCalories     float64
	TotalProteinG     float64
	TotalCarbsG       float64
	TotalFatsG        float64
	Meals             []MealLog
	CaloriesBurned    float64
	Activities        []ActivityLog
	HydrationTotalMl  int
	HydrationTargetMl int
	HydrationLogs     []HydrationLog
}

// ComputeHydrationTargetMl returns the daily hydration target in milliliters
// based on body weight (35 ml/kg), clamped to [1500, 5000] ml.
func ComputeHydrationTargetMl(weightKg *float64) int {
	if weightKg == nil || *weightKg <= 0 || math.IsNaN(*weightKg) || math.IsInf(*weightKg, 0) {
		return DefaultHydrationTargetMl
	}
	target := int(math.Round(*weightKg * HydrationMlPerKg))
	if target < MinHydrationTargetMl {
		return MinHydrationTargetMl
	}
	if target > MaxHydrationTargetMl {
		return MaxHydrationTargetMl
	}
	return target
}

func inRange(v, minVal, maxVal float64) bool {
	return !math.IsNaN(v) && !math.IsInf(v, 0) && v >= minVal && v <= maxVal
}
