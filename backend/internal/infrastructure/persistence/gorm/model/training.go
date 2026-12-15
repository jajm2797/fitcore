package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ExerciseModel maps the exercises table.
type ExerciseModel struct {
	PrimaryKey
	UserID       *uuid.UUID `gorm:"type:uuid;index:idx_exercises_muscle_group_user"`
	Name         string     `gorm:"type:varchar(160);not null"`
	MuscleGroup  string     `gorm:"type:varchar(32);not null;index:idx_exercises_muscle_group_user"`
	Instructions *string    `gorm:"type:text"`
	VisualCue    *string    `gorm:"type:varchar(255)"`
	CreatedAt    time.Time  `gorm:"not null"`
}

// TableName overrides the GORM table name.
func (ExerciseModel) TableName() string { return "exercises" }

// ToDomain converts ExerciseModel to a pure domain Exercise.
func (m ExerciseModel) ToDomain() *entity.Exercise {
	return &entity.Exercise{
		ID:           m.ID,
		UserID:       m.UserID,
		Name:         m.Name,
		MuscleGroup:  entity.MuscleGroup(m.MuscleGroup),
		Instructions: m.Instructions,
		VisualCue:    m.VisualCue,
		CreatedAt:    m.CreatedAt,
	}
}

// ExerciseFromDomain converts a domain Exercise to ExerciseModel.
func ExerciseFromDomain(e *entity.Exercise) ExerciseModel {
	return ExerciseModel{
		PrimaryKey:   PrimaryKey{ID: e.ID},
		UserID:       e.UserID,
		Name:         e.Name,
		MuscleGroup:  string(e.MuscleGroup),
		Instructions: e.Instructions,
		VisualCue:    e.VisualCue,
		CreatedAt:    e.CreatedAt,
	}
}

// WeeklyRoutineModel maps the weekly_routines table.
type WeeklyRoutineModel struct {
	PrimaryKey
	UserID               uuid.UUID              `gorm:"type:uuid;not null;uniqueIndex:weekly_routines_user_weekday_unique"`
	Weekday              int                    `gorm:"type:smallint;not null;uniqueIndex:weekly_routines_user_weekday_unique"`
	Title                string                 `gorm:"type:varchar(120);not null"`
	IncludeDailySpinning bool                   `gorm:"not null;default:false"`
	UpdatedAt            time.Time              `gorm:"not null"`
	Exercises            []RoutineExerciseModel `gorm:"foreignKey:RoutineID;references:ID"`
}

// TableName overrides the GORM table name.
func (WeeklyRoutineModel) TableName() string { return "weekly_routines" }

// ToDomain converts WeeklyRoutineModel to a pure domain WeeklyRoutine.
func (m WeeklyRoutineModel) ToDomain() *entity.WeeklyRoutine {
	exercises := make([]entity.RoutineExercise, 0, len(m.Exercises))
	for _, item := range m.Exercises {
		exercises = append(exercises, *item.ToDomain())
	}
	return &entity.WeeklyRoutine{
		ID:                   m.ID,
		UserID:               m.UserID,
		Weekday:              m.Weekday,
		Title:                m.Title,
		IncludeDailySpinning: m.IncludeDailySpinning,
		UpdatedAt:            m.UpdatedAt,
		Exercises:            exercises,
	}
}

// RoutineExerciseModel maps the routine_exercises table.
type RoutineExerciseModel struct {
	PrimaryKey
	RoutineID   uuid.UUID      `gorm:"type:uuid;not null;index:idx_routine_exercises_routine_sort"`
	ExerciseID  uuid.UUID      `gorm:"type:uuid;not null"`
	Exercise    *ExerciseModel `gorm:"foreignKey:ExerciseID;references:ID"`
	SortOrder   int            `gorm:"type:smallint;not null;index:idx_routine_exercises_routine_sort"`
	TargetSets  int            `gorm:"type:smallint;not null"`
	TargetReps  string         `gorm:"type:varchar(32);not null"`
	RestSeconds int            `gorm:"type:smallint;not null"`
}

// TableName overrides the GORM table name.
func (RoutineExerciseModel) TableName() string { return "routine_exercises" }

// ToDomain converts RoutineExerciseModel to a pure domain RoutineExercise.
func (m RoutineExerciseModel) ToDomain() *entity.RoutineExercise {
	var ex *entity.Exercise
	if m.Exercise != nil && m.Exercise.ID != uuid.Nil {
		ex = m.Exercise.ToDomain()
	}
	return &entity.RoutineExercise{
		ID:          m.ID,
		RoutineID:   m.RoutineID,
		ExerciseID:  m.ExerciseID,
		Exercise:    ex,
		SortOrder:   m.SortOrder,
		TargetSets:  m.TargetSets,
		TargetReps:  m.TargetReps,
		RestSeconds: m.RestSeconds,
	}
}

// WorkoutSessionModel maps the workout_sessions table.
type WorkoutSessionModel struct {
	PrimaryKey
	UserID     uuid.UUID         `gorm:"type:uuid;not null;index:idx_workout_sessions_user_started_at"`
	RoutineID  *uuid.UUID        `gorm:"type:uuid"`
	Title      string            `gorm:"type:varchar(160);not null"`
	StartedAt  time.Time         `gorm:"not null;index:idx_workout_sessions_user_started_at"`
	FinishedAt *time.Time        `gorm:""`
	Notes      *string           `gorm:"type:text"`
	Sets       []WorkoutSetModel `gorm:"foreignKey:SessionID;references:ID"`
}

// TableName overrides the GORM table name.
func (WorkoutSessionModel) TableName() string { return "workout_sessions" }

// ToDomain converts WorkoutSessionModel to a pure domain WorkoutSession.
func (m WorkoutSessionModel) ToDomain() *entity.WorkoutSession {
	sets := make([]entity.WorkoutSet, 0, len(m.Sets))
	for _, s := range m.Sets {
		sets = append(sets, *s.ToDomain())
	}
	return &entity.WorkoutSession{
		ID:         m.ID,
		UserID:     m.UserID,
		RoutineID:  m.RoutineID,
		Title:      m.Title,
		StartedAt:  m.StartedAt,
		FinishedAt: m.FinishedAt,
		Notes:      m.Notes,
		Sets:       sets,
	}
}

// WorkoutSessionFromDomain converts a domain WorkoutSession to WorkoutSessionModel.
func WorkoutSessionFromDomain(s *entity.WorkoutSession) WorkoutSessionModel {
	return WorkoutSessionModel{
		PrimaryKey: PrimaryKey{ID: s.ID},
		UserID:     s.UserID,
		RoutineID:  s.RoutineID,
		Title:      s.Title,
		StartedAt:  s.StartedAt,
		FinishedAt: s.FinishedAt,
		Notes:      s.Notes,
	}
}

// WorkoutSetModel maps the workout_sets table.
type WorkoutSetModel struct {
	PrimaryKey
	SessionID   uuid.UUID `gorm:"type:uuid;not null"`
	ExerciseID  uuid.UUID `gorm:"type:uuid;not null;index:idx_workout_sets_exercise_logged_at"`
	SetNumber   int       `gorm:"type:smallint;not null"`
	Reps        int       `gorm:"type:smallint;not null"`
	WeightValue float64   `gorm:"type:numeric(6,2);not null"`
	WeightUnit  string    `gorm:"type:varchar(4);not null"`
	RPE         *float64  `gorm:"type:numeric(3,1)"`
	RestSeconds *int      `gorm:"type:smallint"`
	LoggedAt    time.Time `gorm:"not null;index:idx_workout_sets_exercise_logged_at"`
}

// TableName overrides the GORM table name.
func (WorkoutSetModel) TableName() string { return "workout_sets" }

// ToDomain converts WorkoutSetModel to a pure domain WorkoutSet.
func (m WorkoutSetModel) ToDomain() *entity.WorkoutSet {
	return &entity.WorkoutSet{
		ID:          m.ID,
		SessionID:   m.SessionID,
		ExerciseID:  m.ExerciseID,
		SetNumber:   m.SetNumber,
		Reps:        m.Reps,
		WeightValue: m.WeightValue,
		WeightUnit:  entity.WeightUnit(m.WeightUnit),
		RPE:         m.RPE,
		RestSeconds: m.RestSeconds,
		LoggedAt:    m.LoggedAt,
	}
}

// WorkoutSetFromDomain converts a domain WorkoutSet to WorkoutSetModel.
func WorkoutSetFromDomain(ws *entity.WorkoutSet) WorkoutSetModel {
	return WorkoutSetModel{
		PrimaryKey:  PrimaryKey{ID: ws.ID},
		SessionID:   ws.SessionID,
		ExerciseID:  ws.ExerciseID,
		SetNumber:   ws.SetNumber,
		Reps:        ws.Reps,
		WeightValue: ws.WeightValue,
		WeightUnit:  string(ws.WeightUnit),
		RPE:         ws.RPE,
		RestSeconds: ws.RestSeconds,
		LoggedAt:    ws.LoggedAt,
	}
}

// SpinningSessionModel maps the spinning_sessions table.
type SpinningSessionModel struct {
	PrimaryKey
	UserID          uuid.UUID `gorm:"type:uuid;not null;index:idx_spinning_sessions_user_performed_at"`
	DurationMinutes int       `gorm:"type:integer;not null"`
	ResistanceLevel int       `gorm:"type:smallint;not null"`
	AvgHeartRate    *int      `gorm:"type:smallint"`
	CaloriesBurned  float64   `gorm:"type:numeric(7,2);not null"`
	Notes           *string   `gorm:"type:text"`
	PerformedAt     time.Time `gorm:"not null;index:idx_spinning_sessions_user_performed_at"`
}

// TableName overrides the GORM table name.
func (SpinningSessionModel) TableName() string { return "spinning_sessions" }

// ToDomain converts SpinningSessionModel to a pure domain SpinningSession.
func (m SpinningSessionModel) ToDomain() *entity.SpinningSession {
	return &entity.SpinningSession{
		ID:              m.ID,
		UserID:          m.UserID,
		DurationMinutes: m.DurationMinutes,
		ResistanceLevel: m.ResistanceLevel,
		AvgHeartRate:    m.AvgHeartRate,
		CaloriesBurned:  m.CaloriesBurned,
		Notes:           m.Notes,
		PerformedAt:     m.PerformedAt,
	}
}

// SpinningSessionFromDomain converts a domain SpinningSession to SpinningSessionModel.
func SpinningSessionFromDomain(s *entity.SpinningSession) SpinningSessionModel {
	return SpinningSessionModel{
		PrimaryKey:      PrimaryKey{ID: s.ID},
		UserID:          s.UserID,
		DurationMinutes: s.DurationMinutes,
		ResistanceLevel: s.ResistanceLevel,
		AvgHeartRate:    s.AvgHeartRate,
		CaloriesBurned:  s.CaloriesBurned,
		Notes:           s.Notes,
		PerformedAt:     s.PerformedAt,
	}
}
