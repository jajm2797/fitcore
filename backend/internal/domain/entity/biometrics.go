package entity

import (
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// BiologicalSex represents biological sex used in metabolic equations.
type BiologicalSex string

const (
	BiologicalSexMale   BiologicalSex = "male"
	BiologicalSexFemale BiologicalSex = "female"
)

// Valid reports whether s is a supported biological sex value.
func (s BiologicalSex) Valid() bool {
	return s == BiologicalSexMale || s == BiologicalSexFemale
}

// ActivityLevel represents the physical activity multiplier category.
type ActivityLevel string

const (
	ActivityLevelSedentary  ActivityLevel = "sedentary"
	ActivityLevelLight      ActivityLevel = "light"
	ActivityLevelModerate   ActivityLevel = "moderate"
	ActivityLevelActive     ActivityLevel = "active"
	ActivityLevelVeryActive ActivityLevel = "very_active"
)

// Valid reports whether a is a supported activity level.
func (a ActivityLevel) Valid() bool {
	switch a {
	case ActivityLevelSedentary, ActivityLevelLight, ActivityLevelModerate, ActivityLevelActive, ActivityLevelVeryActive:
		return true
	default:
		return false
	}
}

// Factor returns the Mifflin-St Jeor physical activity multiplier.
func (a ActivityLevel) Factor() float64 {
	switch a {
	case ActivityLevelSedentary:
		return 1.2
	case ActivityLevelLight:
		return 1.375
	case ActivityLevelModerate:
		return 1.55
	case ActivityLevelActive:
		return 1.725
	case ActivityLevelVeryActive:
		return 1.9
	default:
		return 1.2
	}
}

// GoalType represents the user's primary body-composition objective.
type GoalType string

const (
	GoalTypeLoseFat    GoalType = "lose_fat"
	GoalTypeMaintain   GoalType = "maintain"
	GoalTypeGainMuscle GoalType = "gain_muscle"
)

// Valid reports whether g is a supported goal type.
func (g GoalType) Valid() bool {
	switch g {
	case GoalTypeLoseFat, GoalTypeMaintain, GoalTypeGainMuscle:
		return true
	default:
		return false
	}
}

// CalorieDelta returns the daily kcal adjustment applied to TDEE.
func (g GoalType) CalorieDelta() float64 {
	switch g {
	case GoalTypeLoseFat:
		return -450
	case GoalTypeGainMuscle:
		return 300
	default:
		return 0
	}
}

// BMICategory represents the WHO Body Mass Index classification.
type BMICategory string

const (
	BMICategoryUnderweight BMICategory = "underweight"
	BMICategoryNormal      BMICategory = "normal"
	BMICategoryOverweight  BMICategory = "overweight"
	BMICategoryObese       BMICategory = "obese"
)

const (
	MinHeightCm   = 100.0
	MaxHeightCm   = 250.0
	MinWeightKg   = 30.0
	MaxWeightKg   = 300.0
	MinAgeYears   = 14
	MaxAgeYears   = 100
	MinBodyFatPct = 1.0
	MaxBodyFatPct = 75.0
	MinWaistCm    = 30.0
	MaxWaistCm    = 250.0
)

// UserBiometrics holds a user's core anthropometric profile.
type UserBiometrics struct {
	ID            uuid.UUID
	UserID        uuid.UUID
	BirthDate     time.Time
	BiologicalSex BiologicalSex
	HeightCm      float64
	ActivityLevel ActivityLevel
	GoalType      GoalType
	CreatedAt     time.Time
	UpdatedAt     time.Time
}

// AgeAt computes completed years of age at the reference date in UTC.
func (b UserBiometrics) AgeAt(ref time.Time) int {
	refUTC := ref.UTC()
	dobUTC := b.BirthDate.UTC()
	years := refUTC.Year() - dobUTC.Year()
	if refUTC.Month() < dobUTC.Month() || (refUTC.Month() == dobUTC.Month() && refUTC.Day() < dobUTC.Day()) {
		years--
	}
	return years
}

// Validate checks domain invariants for a biometric profile.
func (b UserBiometrics) Validate(ref time.Time) error {
	if b.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if b.BirthDate.IsZero() {
		return domain.NewValidationError("birth_date is required")
	}
	age := b.AgeAt(ref)
	if age < MinAgeYears || age > MaxAgeYears {
		return domain.NewValidationError("age must be between 14 and 100 years")
	}
	if !b.BiologicalSex.Valid() {
		return domain.NewValidationError("biological_sex must be 'male' or 'female'")
	}
	if b.HeightCm < MinHeightCm || b.HeightCm > MaxHeightCm {
		return domain.NewValidationError("height_cm must be between 100 and 250")
	}
	if !b.ActivityLevel.Valid() {
		return domain.NewValidationError("activity_level must be one of: sedentary, light, moderate, active, very_active")
	}
	if !b.GoalType.Valid() {
		return domain.NewValidationError("goal_type must be one of: lose_fat, maintain, gain_muscle")
	}
	return nil
}

// WeightLog represents a point-in-time weight and optional body-composition measurement.
type WeightLog struct {
	ID         uuid.UUID
	UserID     uuid.UUID
	WeightKg   float64
	BodyFatPct *float64
	WaistCm    *float64
	Notes      *string
	RecordedAt time.Time
	CreatedAt  time.Time
}

// Validate checks domain invariants for a weight log entry.
func (w *WeightLog) Validate() error {
	if w.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	if w.WeightKg < MinWeightKg || w.WeightKg > MaxWeightKg {
		return domain.NewValidationError("weight_kg must be between 30 and 300")
	}
	if w.BodyFatPct != nil && (*w.BodyFatPct < MinBodyFatPct || *w.BodyFatPct > MaxBodyFatPct) {
		return domain.NewValidationError("body_fat_pct must be between 1 and 75")
	}
	if w.WaistCm != nil && (*w.WaistCm < MinWaistCm || *w.WaistCm > MaxWaistCm) {
		return domain.NewValidationError("waist_cm must be between 30 and 250")
	}
	if w.Notes != nil {
		trimmed := strings.TrimSpace(*w.Notes)
		if utf8.RuneCountInString(trimmed) > 500 {
			return domain.NewValidationError("notes must not exceed 500 characters")
		}
		if trimmed == "" {
			w.Notes = nil
		} else {
			w.Notes = &trimmed
		}
	}
	return nil
}

// MacroTargets holds daily macronutrient targets in grams.
type MacroTargets struct {
	ProteinGrams int
	CarbsGrams   int
	FatGrams     int
}

// MetabolicMetrics aggregates derived anthropometric and energy expenditure indicators.
type MetabolicMetrics struct {
	AgeYears       int
	BMI            float64
	BMICategory    BMICategory
	BMR            float64
	TDEE           float64
	TargetCalories int
	Macros         MacroTargets
}
