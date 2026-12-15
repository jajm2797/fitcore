package training

import (
	"context"
	"strings"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// SearchExercisesUseCase searches the global and user-owned exercise catalog.
type SearchExercisesUseCase struct {
	repo repository.ExerciseRepository
}

// NewSearchExercisesUseCase constructs a SearchExercisesUseCase.
func NewSearchExercisesUseCase(repo repository.ExerciseRepository) *SearchExercisesUseCase {
	return &SearchExercisesUseCase{repo: repo}
}

// Execute returns matching exercises for optional muscleGroup and query.
func (uc *SearchExercisesUseCase) Execute(
	ctx context.Context,
	userID uuid.UUID,
	muscleGroup *entity.MuscleGroup,
	query string,
	limit int,
) ([]entity.Exercise, error) {
	if userID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	if muscleGroup != nil && !muscleGroup.IsValid() {
		return nil, domain.NewValidationError("muscle_group must be one of chest, back, biceps, triceps, shoulders, traps, core, quads, hamstrings")
	}
	if limit <= 0 {
		limit = 50
	} else if limit > 100 {
		limit = 100
	}
	return uc.repo.Search(ctx, userID, muscleGroup, strings.TrimSpace(query), limit)
}

// CreateExerciseInput holds fields for creating a custom user exercise.
type CreateExerciseInput struct {
	UserID       uuid.UUID
	Name         string
	MuscleGroup  entity.MuscleGroup
	Instructions *string
	VisualCue    *string
}

// CreateExerciseUseCase creates a custom exercise scoped to the authenticated user.
type CreateExerciseUseCase struct {
	repo repository.ExerciseRepository
}

// NewCreateExerciseUseCase constructs a CreateExerciseUseCase.
func NewCreateExerciseUseCase(repo repository.ExerciseRepository) *CreateExerciseUseCase {
	return &CreateExerciseUseCase{repo: repo}
}

// Execute validates and persists a custom exercise.
func (uc *CreateExerciseUseCase) Execute(ctx context.Context, in CreateExerciseInput) (*entity.Exercise, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	uid := in.UserID
	ex := &entity.Exercise{
		UserID:       &uid,
		Name:         in.Name,
		MuscleGroup:  in.MuscleGroup,
		Instructions: in.Instructions,
		VisualCue:    in.VisualCue,
	}
	if err := ex.Validate(); err != nil {
		return nil, err
	}
	if err := uc.repo.Create(ctx, ex); err != nil {
		return nil, err
	}
	return ex, nil
}
