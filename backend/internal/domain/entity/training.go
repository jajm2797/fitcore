package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// MuscleGroup identifies a target anatomical muscle group for exercises.
type MuscleGroup string

const (
	MuscleGroupChest      MuscleGroup = "chest"
	MuscleGroupBack       MuscleGroup = "back"
	MuscleGroupBiceps     MuscleGroup = "biceps"
	MuscleGroupTriceps    MuscleGroup = "triceps"
	MuscleGroupShoulders  MuscleGroup = "shoulders"
	MuscleGroupTraps      MuscleGroup = "traps"
	MuscleGroupCore       MuscleGroup = "core"
	MuscleGroupQuads      MuscleGroup = "quads"
	MuscleGroupHamstrings MuscleGroup = "hamstrings"
)

// IsValid reports whether m is one of the 9 supported muscle groups.
func (m MuscleGroup) IsValid() bool {
	switch m {
	case MuscleGroupChest,
		MuscleGroupBack,
		MuscleGroupBiceps,
		MuscleGroupTriceps,
		MuscleGroupShoulders,
		MuscleGroupTraps,
		MuscleGroupCore,
		MuscleGroupQuads,
		MuscleGroupHamstrings:
		return true
	default:
		return false
	}
}

// Exercise represents a catalog or user-defined strength exercise.
type Exercise struct {
	ID           uuid.UUID
	UserID       *uuid.UUID
	Name         string
	MuscleGroup  MuscleGroup
	Instructions *string
	VisualCue    *string
	CreatedAt    time.Time
}

// Validate checks exercise fields using rune counts for UTF-8 safety.
func (e *Exercise) Validate() error {
	name := strings.TrimSpace(e.Name)
	if name == "" || utf8.RuneCountInString(name) > 160 {
		return domain.NewValidationError("exercise name must be between 1 and 160 characters")
	}
	e.Name = name

	if !e.MuscleGroup.IsValid() {
		return domain.NewValidationError("muscle_group must be one of chest, back, biceps, triceps, shoulders, traps, core, quads, hamstrings")
	}

	if e.Instructions != nil {
		trimmed := strings.TrimSpace(*e.Instructions)
		if trimmed == "" {
			e.Instructions = nil
		} else if utf8.RuneCountInString(trimmed) > 2000 {
			return domain.NewValidationError("instructions must not exceed 2000 characters")
		} else {
			e.Instructions = &trimmed
		}
	}

	if e.VisualCue != nil {
		trimmed := strings.TrimSpace(*e.VisualCue)
		if trimmed == "" {
			e.VisualCue = nil
		} else if utf8.RuneCountInString(trimmed) > 255 {
			return domain.NewValidationError("visual_cue must not exceed 255 characters")
		} else {
			e.VisualCue = &trimmed
		}
	}

	return nil
}

// RoutineExercise defines an exercise slot within a weekly routine day.
type RoutineExercise struct {
	ID          uuid.UUID
	RoutineID   uuid.UUID
	ExerciseID  uuid.UUID
	Exercise    *Exercise
	SortOrder   int
	TargetSets  int
	TargetReps  string
	RestSeconds int
}

// Validate checks routine exercise slot bounds.
func (re *RoutineExercise) Validate() error {
	if re.ExerciseID == uuid.Nil {
		return domain.NewValidationError("exercise_id is required")
	}
	if re.SortOrder < 0 {
		return domain.NewValidationError("sort_order must be >= 0")
	}
	if re.TargetSets < 1 || re.TargetSets > 20 {
		return domain.NewValidationError("target_sets must be between 1 and 20")
	}
	reps := strings.TrimSpace(re.TargetReps)
	if reps == "" || utf8.RuneCountInString(reps) > 32 {
		return domain.NewValidationError("target_reps must be between 1 and 32 characters")
	}
	re.TargetReps = reps
	if re.RestSeconds < 15 || re.RestSeconds > 600 {
		return domain.NewValidationError("rest_seconds must be between 15 and 600")
	}
	return nil
}

// WeeklyRoutine represents a user's planned workout for a specific weekday (1=Monday .. 7=Sunday).
type WeeklyRoutine struct {
	ID                   uuid.UUID
	UserID               uuid.UUID
	Weekday              int
	Title                string
	IncludeDailySpinning bool
	UpdatedAt            time.Time
	Exercises            []RoutineExercise
}

// Validate checks weekday, title, and each planned exercise slot.
func (r *WeeklyRoutine) Validate() error {
	if r.UserID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	if r.Weekday < 1 || r.Weekday > 7 {
		return domain.NewValidationError("weekday must be between 1 and 7")
	}
	title := strings.TrimSpace(r.Title)
	if title == "" || utf8.RuneCountInString(title) > 120 {
		return domain.NewValidationError("routine title must be between 1 and 120 characters")
	}
	r.Title = title
	for i := range r.Exercises {
		if err := r.Exercises[i].Validate(); err != nil {
			return err
		}
	}
	return nil
}

// WeightUnit represents a load unit for resistance training sets.
type WeightUnit string

const (
	WeightUnitKg WeightUnit = "kg"
	WeightUnitLb WeightUnit = "lb"
)

const poundsPerKilogram = 2.20462262185

// IsValid reports whether u is 'kg' or 'lb'.
func (u WeightUnit) IsValid() bool {
	return u == WeightUnitKg || u == WeightUnitLb
}

// ConvertWeight converts a weight value between kg and lb, rounded to 2 decimal places.
func ConvertWeight(value float64, from, to WeightUnit) (float64, error) {
	if !from.IsValid() || !to.IsValid() {
		return 0, domain.NewValidationError("weight_unit must be 'kg' or 'lb'")
	}
	if value < 0 {
		return 0, domain.NewValidationError("weight_value must be >= 0")
	}
	if from == to {
		return math.Round(value*100) / 100, nil
	}
	if from == WeightUnitKg && to == WeightUnitLb {
		return math.Round(value*poundsPerKilogram*100) / 100, nil
	}
	return math.Round((value/poundsPerKilogram)*100) / 100, nil
}

// WorkoutSession represents an active or completed strength training session.
type WorkoutSession struct {
	ID         uuid.UUID
	UserID     uuid.UUID
	RoutineID  *uuid.UUID
	Title      string
	StartedAt  time.Time
	FinishedAt *time.Time
	Notes      *string
	Sets       []WorkoutSet
}

// Validate checks workout session fields.
func (s *WorkoutSession) Validate() error {
	if s.UserID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	title := strings.TrimSpace(s.Title)
	if title == "" || utf8.RuneCountInString(title) > 160 {
		return domain.NewValidationError("workout title must be between 1 and 160 characters")
	}
	s.Title = title
	if s.Notes != nil {
		trimmed := strings.TrimSpace(*s.Notes)
		if trimmed == "" {
			s.Notes = nil
		} else if utf8.RuneCountInString(trimmed) > 2000 {
			return domain.NewValidationError("notes must not exceed 2000 characters")
		} else {
			s.Notes = &trimmed
		}
	}
	return nil
}

// WorkoutSet represents a single logged resistance set within a workout session.
type WorkoutSet struct {
	ID          uuid.UUID
	SessionID   uuid.UUID
	ExerciseID  uuid.UUID
	SetNumber   int
	Reps        int
	WeightValue float64
	WeightUnit  WeightUnit
	RPE         *float64
	RestSeconds *int
	LoggedAt    time.Time
}

// Validate checks workout set bounds.
func (ws *WorkoutSet) Validate() error {
	if ws.SessionID == uuid.Nil {
		return domain.NewValidationError("session_id is required")
	}
	if ws.ExerciseID == uuid.Nil {
		return domain.NewValidationError("exercise_id is required")
	}
	if ws.SetNumber < 1 || ws.SetNumber > 30 {
		return domain.NewValidationError("set_number must be between 1 and 30")
	}
	if ws.Reps < 1 || ws.Reps > 200 {
		return domain.NewValidationError("reps must be between 1 and 200")
	}
	if ws.WeightValue < 0 || ws.WeightValue > 1000 || math.IsNaN(ws.WeightValue) || math.IsInf(ws.WeightValue, 0) {
		return domain.NewValidationError("weight_value must be between 0 and 1000")
	}
	if !ws.WeightUnit.IsValid() {
		return domain.NewValidationError("weight_unit must be 'kg' or 'lb'")
	}
	if ws.RPE != nil {
		rpe := *ws.RPE
		if rpe < 1 || rpe > 10 || math.IsNaN(rpe) || math.IsInf(rpe, 0) {
			return domain.NewValidationError("rpe must be between 1 and 10")
		}
	}
	if ws.RestSeconds != nil {
		if *ws.RestSeconds < 0 || *ws.RestSeconds > 600 {
			return domain.NewValidationError("rest_seconds must be between 0 and 600")
		}
	}
	return nil
}

// SpinningSession represents a stationary bike / spinning cardio session.
type SpinningSession struct {
	ID              uuid.UUID
	UserID          uuid.UUID
	DurationMinutes int
	ResistanceLevel int
	AvgHeartRate    *int
	CaloriesBurned  float64
	Notes           *string
	PerformedAt     time.Time
}

// Validate checks spinning session bounds.
func (ss *SpinningSession) Validate() error {
	if ss.UserID == uuid.Nil {
		return domain.ErrUnauthorized
	}
	if ss.DurationMinutes < 1 || ss.DurationMinutes > 300 {
		return domain.NewValidationError("duration_minutes must be between 1 and 300")
	}
	if ss.ResistanceLevel < 1 || ss.ResistanceLevel > 10 {
		return domain.NewValidationError("resistance_level must be between 1 and 10")
	}
	if ss.AvgHeartRate != nil {
		if *ss.AvgHeartRate < 40 || *ss.AvgHeartRate > 230 {
			return domain.NewValidationError("avg_heart_rate must be between 40 and 230")
		}
	}
	if ss.CaloriesBurned < 0 || ss.CaloriesBurned > 4000 || math.IsNaN(ss.CaloriesBurned) || math.IsInf(ss.CaloriesBurned, 0) {
		return domain.NewValidationError("calories_burned must be between 0 and 4000")
	}
	if ss.Notes != nil {
		trimmed := strings.TrimSpace(*ss.Notes)
		if trimmed == "" {
			ss.Notes = nil
		} else if utf8.RuneCountInString(trimmed) > 2000 {
			return domain.NewValidationError("notes must not exceed 2000 characters")
		} else {
			ss.Notes = &trimmed
		}
	}
	return nil
}

// DailySpinningSummary aggregates spinning sessions for a single local date.
type DailySpinningSummary struct {
	Date                 string
	TotalCaloriesBurned  float64
	TotalDurationMinutes int
	Sessions             []SpinningSession
}

// EstimateSpinningCalories estimates calories burned using body weight (kg),
// duration (minutes), resistance level (1..10), and optional average heart rate.
func EstimateSpinningCalories(weightKg float64, durationMinutes int, resistanceLevel int, avgHeartRate *int) float64 {
	if weightKg <= 0 {
		weightKg = 70.0
	}
	if durationMinutes <= 0 {
		return 0
	}
	if resistanceLevel < 1 {
		resistanceLevel = 1
	} else if resistanceLevel > 10 {
		resistanceLevel = 10
	}

	// Base MET scales from 4.0 (light spin, level 1) to 11.65 (high resistance, level 10).
	met := 4.0 + float64(resistanceLevel-1)*0.85
	if avgHeartRate != nil && *avgHeartRate >= 40 && *avgHeartRate <= 230 {
		hrFactor := float64(*avgHeartRate) / 135.0
		if hrFactor < 0.80 {
			hrFactor = 0.80
		} else if hrFactor > 1.30 {
			hrFactor = 1.30
		}
		met = met*0.70 + (met*hrFactor)*0.30
	}

	calories := met * weightKg * (float64(durationMinutes) / 60.0)
	if calories > 4000 {
		calories = 4000
	}
	return math.Round(calories*10) / 10
}
