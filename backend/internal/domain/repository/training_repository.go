package repository

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ExerciseRepository defines persistence operations for the exercise catalog.
type ExerciseRepository interface {
	Search(ctx context.Context, userID uuid.UUID, muscleGroup *entity.MuscleGroup, query string, limit int) ([]entity.Exercise, error)
	Create(ctx context.Context, ex *entity.Exercise) error
	FindAccessibleByIDs(ctx context.Context, userID uuid.UUID, ids []uuid.UUID) (map[uuid.UUID]entity.Exercise, error)
}

// RoutineRepository defines persistence operations for weekly routines.
type RoutineRepository interface {
	ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error)
	FindByUserAndWeekday(ctx context.Context, userID uuid.UUID, weekday int) (*entity.WeeklyRoutine, error)
	ReplaceDay(ctx context.Context, routine *entity.WeeklyRoutine) error
}

// WorkoutRepository defines persistence operations for live workout sessions and sets.
type WorkoutRepository interface {
	CreateSession(ctx context.Context, session *entity.WorkoutSession) error
	FindSessionByIDAndUser(ctx context.Context, sessionID, userID uuid.UUID) (*entity.WorkoutSession, error)
	AddSet(ctx context.Context, userID uuid.UUID, set *entity.WorkoutSet) error
	FinishSession(ctx context.Context, sessionID, userID uuid.UUID, finishedAt time.Time, notes *string) (*entity.WorkoutSession, error)
	ListExerciseHistory(ctx context.Context, userID, exerciseID uuid.UUID, limit int) ([]entity.WorkoutSet, error)
	ListFinishedByUserAndDateRange(ctx context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.WorkoutSession, error)
}

// SpinningRepository defines persistence operations for spinning cardio sessions.
type SpinningRepository interface {
	Create(ctx context.Context, session *entity.SpinningSession) error
	ListByUserAndDateRange(ctx context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.SpinningSession, error)
}
