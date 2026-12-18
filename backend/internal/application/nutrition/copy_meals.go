package nutrition

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// CopyMealsInput specifies the source date, target date, timezone, and optional meal_type filter.
type CopyMealsInput struct {
	UserID     uuid.UUID
	SourceDate time.Time // Parsed in Loc
	TargetDate time.Time // Parsed in Loc
	Loc        *time.Location
	MealType   *entity.MealType
}

// CopyMealsUseCase clones meal logs from SourceDate into TargetDate for the authenticated user.
type CopyMealsUseCase struct {
	meals repository.MealLogRepository
}

// NewCopyMealsUseCase constructs a CopyMealsUseCase.
func NewCopyMealsUseCase(meals repository.MealLogRepository) *CopyMealsUseCase {
	return &CopyMealsUseCase{meals: meals}
}

// Execute finds matching meal logs on SourceDate in Loc and clones them onto TargetDate.
func (uc *CopyMealsUseCase) Execute(ctx context.Context, in CopyMealsInput) ([]entity.MealLog, error) {
	if in.UserID == uuid.Nil {
		return nil, domain.ErrUnauthorized
	}
	loc := in.Loc
	if loc == nil {
		loc = time.UTC
	}
	if in.MealType != nil && !in.MealType.Valid() {
		return nil, domain.NewValidationError("meal_type must be breakfast, lunch, dinner, or snack")
	}

	sourceStart := time.Date(in.SourceDate.Year(), in.SourceDate.Month(), in.SourceDate.Day(), 0, 0, 0, 0, loc)
	sourceEnd := sourceStart.AddDate(0, 0, 1)

	targetYear, targetMonth, targetDay := in.TargetDate.Year(), in.TargetDate.Month(), in.TargetDate.Day()
	if sourceStart.Year() == targetYear && sourceStart.Month() == targetMonth && sourceStart.Day() == targetDay {
		return nil, domain.NewValidationError("source_date and target_date must be different")
	}

	existing, err := uc.meals.ListByUserAndDateRange(ctx, in.UserID, sourceStart.UTC(), sourceEnd.UTC())
	if err != nil {
		return nil, err
	}

	copied := make([]entity.MealLog, 0, len(existing))
	for _, src := range existing {
		if in.MealType != nil && src.MealType != *in.MealType {
			continue
		}
		localSrc := src.LoggedAt.In(loc)
		targetLoggedAt := time.Date(
			targetYear, targetMonth, targetDay,
			localSrc.Hour(), localSrc.Minute(), localSrc.Second(), localSrc.Nanosecond(),
			loc,
		).UTC()

		clone := entity.MealLog{
			UserID:   in.UserID,
			MealType: src.MealType,
			Name:     src.Name,
			Source:   src.Source,
			Calories: src.Calories,
			ProteinG: src.ProteinG,
			CarbsG:   src.CarbsG,
			FatsG:    src.FatsG,
			Notes:    src.Notes,
			LoggedAt: targetLoggedAt,
		}
		if err := clone.Validate(); err != nil {
			return nil, err
		}
		copied = append(copied, clone)
	}

	if err := uc.meals.CreateBatch(ctx, copied); err != nil {
		return nil, err
	}

	return copied, nil
}
