package training

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// StartWorkoutSessionInput holds parameters to begin a live workout session.
type StartWorkoutSessionInput struct {
	UserID    uuid.UUID
	RoutineID *uuid.UUID
	Title     string
	Notes     *string
}

// StartWorkoutSessionUseCase starts a new workout session for the user.
type StartWorkoutSessionUseCase struct {
	workouts repository.WorkoutRepository
	routines repository.RoutineRepository
}

// NewStartWorkoutSessionUseCase constructs a StartWorkoutSessionUseCase.
func NewStartWorkoutSessionUseCase(
	workouts repository.WorkoutRepository,
	routines repository.RoutineRepository,
) *StartWorkoutSessionUseCase {
	return &StartWorkoutSessionUseCase{
		workouts: workouts,
		routines: routines,
	}
}

// Execute validates and creates a new workout session.
func (uc *StartWorkoutSessionUseCase) Execute(ctx context.Context, in StartWorkoutSessionInput) (*entity.WorkoutSession, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}

	if in.RoutineID != nil && *in.RoutineID != uuid.Nil && uc.routines != nil {
		list, err := uc.routines.ListByUser(ctx, in.UserID)
		if err != nil {
			return nil, err
		}
		owned := false
		for _, r := range list {
			if r.ID == *in.RoutineID {
				owned = true
				break
			}
		}
		if !owned {
			return nil, domain.ErrRoutineNotFound
		}
	}

	session := &entity.WorkoutSession{
		UserID:    in.UserID,
		RoutineID: in.RoutineID,
		Title:     in.Title,
		StartedAt: time.Now().UTC(),
		Notes:     in.Notes,
	}
	if err := session.Validate(); err != nil {
		return nil, err
	}
	if err := uc.workouts.CreateSession(ctx, session); err != nil {
		return nil, err
	}
	return session, nil
}

// LogWorkoutSetInput holds fields for logging a set in an active workout session.
type LogWorkoutSetInput struct {
	UserID      uuid.UUID
	SessionID   uuid.UUID
	ExerciseID  uuid.UUID
	SetNumber   int
	Reps        int
	WeightValue float64
	WeightUnit  entity.WeightUnit
	RPE         *float64
	RestSeconds *int
}

// LogWorkoutSetUseCase logs a strength set inside a user-owned workout session.
type LogWorkoutSetUseCase struct {
	workouts  repository.WorkoutRepository
	exercises repository.ExerciseRepository
}

// NewLogWorkoutSetUseCase constructs a LogWorkoutSetUseCase.
func NewLogWorkoutSetUseCase(
	workouts repository.WorkoutRepository,
	exercises repository.ExerciseRepository,
) *LogWorkoutSetUseCase {
	return &LogWorkoutSetUseCase{
		workouts:  workouts,
		exercises: exercises,
	}
}

// Execute validates and records a set in the session.
func (uc *LogWorkoutSetUseCase) Execute(ctx context.Context, in LogWorkoutSetInput) (*entity.WorkoutSet, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	set := &entity.WorkoutSet{
		SessionID:   in.SessionID,
		ExerciseID:  in.ExerciseID,
		SetNumber:   in.SetNumber,
		Reps:        in.Reps,
		WeightValue: in.WeightValue,
		WeightUnit:  in.WeightUnit,
		RPE:         in.RPE,
		RestSeconds: in.RestSeconds,
		LoggedAt:    time.Now().UTC(),
	}
	if err := set.Validate(); err != nil {
		return nil, err
	}

	accessible, err := uc.exercises.FindAccessibleByIDs(ctx, in.UserID, []uuid.UUID{in.ExerciseID})
	if err != nil {
		return nil, err
	}
	if _, ok := accessible[in.ExerciseID]; !ok {
		return nil, domain.ErrExerciseNotFound
	}

	if err := uc.workouts.AddSet(ctx, in.UserID, set); err != nil {
		return nil, err
	}
	return set, nil
}

// FinishWorkoutSessionUseCase marks a user-owned workout session as completed.
type FinishWorkoutSessionUseCase struct {
	workouts repository.WorkoutRepository
}

// NewFinishWorkoutSessionUseCase constructs a FinishWorkoutSessionUseCase.
func NewFinishWorkoutSessionUseCase(workouts repository.WorkoutRepository) *FinishWorkoutSessionUseCase {
	return &FinishWorkoutSessionUseCase{workouts: workouts}
}

// Execute finishes the session at the current UTC timestamp.
func (uc *FinishWorkoutSessionUseCase) Execute(
	ctx context.Context,
	userID, sessionID uuid.UUID,
	notes *string,
) (*entity.WorkoutSession, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if sessionID == uuid.Nil {
		return nil, domain.NewValidationError("invalid session id")
	}
	return uc.workouts.FinishSession(ctx, sessionID, userID, time.Now().UTC(), notes)
}

// GetExerciseHistoryUseCase retrieves recent sets for an exercise scoped to the user.
type GetExerciseHistoryUseCase struct {
	workouts  repository.WorkoutRepository
	exercises repository.ExerciseRepository
}

// NewGetExerciseHistoryUseCase constructs a GetExerciseHistoryUseCase.
func NewGetExerciseHistoryUseCase(
	workouts repository.WorkoutRepository,
	exercises repository.ExerciseRepository,
) *GetExerciseHistoryUseCase {
	return &GetExerciseHistoryUseCase{
		workouts:  workouts,
		exercises: exercises,
	}
}

// Execute returns up to limit recent sets for exerciseID belonging to userID.
func (uc *GetExerciseHistoryUseCase) Execute(
	ctx context.Context,
	userID, exerciseID uuid.UUID,
	limit int,
) ([]entity.WorkoutSet, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if exerciseID == uuid.Nil {
		return nil, domain.NewValidationError("invalid exercise id")
	}
	if uc.exercises != nil {
		accessible, err := uc.exercises.FindAccessibleByIDs(ctx, userID, []uuid.UUID{exerciseID})
		if err != nil {
			return nil, err
		}
		if _, ok := accessible[exerciseID]; !ok {
			return nil, domain.ErrExerciseNotFound
		}
	}
	if limit <= 0 {
		limit = 10
	} else if limit > 50 {
		limit = 50
	}
	return uc.workouts.ListExerciseHistory(ctx, userID, exerciseID, limit)
}
