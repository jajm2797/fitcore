package training

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// ListWeeklyRoutinesUseCase lists all configured weekday routines for a user.
type ListWeeklyRoutinesUseCase struct {
	repo repository.RoutineRepository
}

// NewListWeeklyRoutinesUseCase constructs a ListWeeklyRoutinesUseCase.
func NewListWeeklyRoutinesUseCase(repo repository.RoutineRepository) *ListWeeklyRoutinesUseCase {
	return &ListWeeklyRoutinesUseCase{repo: repo}
}

// Execute returns the user's weekly routines ordered by weekday.
func (uc *ListWeeklyRoutinesUseCase) Execute(ctx context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	return uc.repo.ListByUser(ctx, userID)
}

// RoutineExerciseSlotInput defines an exercise slot when replacing a routine day.
type RoutineExerciseSlotInput struct {
	ExerciseID  uuid.UUID
	SortOrder   int
	TargetSets  int
	TargetReps  string
	RestSeconds int
}

// UpsertRoutineDayInput holds the full day plan to atomically replace.
type UpsertRoutineDayInput struct {
	UserID               uuid.UUID
	Weekday              int
	Title                string
	IncludeDailySpinning bool
	Exercises            []RoutineExerciseSlotInput
}

// UpsertRoutineDayUseCase validates and atomically replaces a user's routine for a weekday.
type UpsertRoutineDayUseCase struct {
	routines  repository.RoutineRepository
	exercises repository.ExerciseRepository
}

// NewUpsertRoutineDayUseCase constructs an UpsertRoutineDayUseCase.
func NewUpsertRoutineDayUseCase(
	routines repository.RoutineRepository,
	exercises repository.ExerciseRepository,
) *UpsertRoutineDayUseCase {
	return &UpsertRoutineDayUseCase{
		routines:  routines,
		exercises: exercises,
	}
}

// Execute replaces the routine for the given weekday, verifying every exercise is accessible to userID.
func (uc *UpsertRoutineDayUseCase) Execute(ctx context.Context, in UpsertRoutineDayInput) (*entity.WeeklyRoutine, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if len(in.Exercises) > 30 {
		return nil, domain.NewValidationError("routine day cannot exceed 30 exercises")
	}

	slots := make([]entity.RoutineExercise, 0, len(in.Exercises))
	uniqueIDs := make([]uuid.UUID, 0, len(in.Exercises))
	seen := make(map[uuid.UUID]struct{}, len(in.Exercises))
	for i, item := range in.Exercises {
		sortOrder := item.SortOrder
		if sortOrder == 0 && i > 0 {
			sortOrder = i
		}
		slots = append(slots, entity.RoutineExercise{
			ExerciseID:  item.ExerciseID,
			SortOrder:   sortOrder,
			TargetSets:  item.TargetSets,
			TargetReps:  item.TargetReps,
			RestSeconds: item.RestSeconds,
		})
		if item.ExerciseID != uuid.Nil {
			if _, ok := seen[item.ExerciseID]; !ok {
				seen[item.ExerciseID] = struct{}{}
				uniqueIDs = append(uniqueIDs, item.ExerciseID)
			}
		}
	}

	routine := &entity.WeeklyRoutine{
		UserID:               in.UserID,
		Weekday:              in.Weekday,
		Title:                in.Title,
		IncludeDailySpinning: in.IncludeDailySpinning,
		UpdatedAt:            time.Now().UTC(),
		Exercises:            slots,
	}
	if err := routine.Validate(); err != nil {
		return nil, err
	}

	if len(uniqueIDs) > 0 {
		accessible, err := uc.exercises.FindAccessibleByIDs(ctx, in.UserID, uniqueIDs)
		if err != nil {
			return nil, err
		}
		for _, id := range uniqueIDs {
			if _, ok := accessible[id]; !ok {
				return nil, domain.NewValidationError("one or more exercises do not exist or are not accessible")
			}
		}
	}

	if err := uc.routines.ReplaceDay(ctx, routine); err != nil {
		return nil, err
	}
	return routine, nil
}
