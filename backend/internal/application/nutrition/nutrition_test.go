package nutrition

import (
	"context"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

type fakeMealRepo struct {
	items []entity.MealLog
}

func (f *fakeMealRepo) Create(_ context.Context, entry *entity.MealLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	f.items = append(f.items, *entry)
	return nil
}

func (f *fakeMealRepo) CreateBatch(ctx context.Context, entries []entity.MealLog) error {
	for i := range entries {
		if err := f.Create(ctx, &entries[i]); err != nil {
			return err
		}
	}
	return nil
}

func (f *fakeMealRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.MealLog, error) {
	var out []entity.MealLog
	for _, it := range f.items {
		if it.UserID == userID && !it.LoggedAt.Before(start) && it.LoggedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

func (f *fakeMealRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, it := range f.items {
		if it.ID == id && it.UserID == userID {
			f.items = append(f.items[:i], f.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrMealLogNotFound
}

type fakeHydrationRepo struct {
	items []entity.HydrationLog
}

func (f *fakeHydrationRepo) Create(_ context.Context, entry *entity.HydrationLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	f.items = append(f.items, *entry)
	return nil
}

func (f *fakeHydrationRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.HydrationLog, error) {
	var out []entity.HydrationLog
	for _, it := range f.items {
		if it.UserID == userID && !it.LoggedAt.Before(start) && it.LoggedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

type fakeWeightRepo struct {
	latest *entity.WeightLog
	err    error
}

func (f *fakeWeightRepo) Create(_ context.Context, _ *entity.WeightLog) error { return nil }
func (f *fakeWeightRepo) FindLatestByUserID(_ context.Context, _ uuid.UUID) (*entity.WeightLog, error) {
	return f.latest, f.err
}
func (f *fakeWeightRepo) ListByUserID(_ context.Context, _ uuid.UUID, _, _ int) ([]entity.WeightLog, error) {
	return nil, nil
}
func (f *fakeWeightRepo) ListByUserAndDateRange(_ context.Context, _ uuid.UUID, _, _ time.Time) ([]entity.WeightLog, error) {
	return nil, nil
}

type fakeEstimator struct {
	res *entity.MealEstimate
	err error
}

func (f *fakeEstimator) EstimateFromImage(_ context.Context, _ string, _ []byte, _ string) (*entity.MealEstimate, error) {
	return f.res, f.err
}

func TestLogAndDailySummary(t *testing.T) {
	ctx := context.Background()
	userID := uuid.New()
	meals := &fakeMealRepo{}
	hydration := &fakeHydrationRepo{}
	weights := &fakeWeightRepo{latest: &entity.WeightLog{WeightKg: 80}}

	logMeal := NewLogMealUseCase(meals)
	logHydration := NewLogHydrationUseCase(hydration)
	getDaily := NewGetDailyIntakeUseCase(meals, hydration, weights, nil)

	ts := time.Date(2026, 12, 14, 13, 0, 0, 0, time.UTC)
	_, err := logMeal.Execute(ctx, LogMealInput{
		UserID:   userID,
		MealType: entity.MealTypeLunch,
		Name:     "Salmón con quinoa",
		Source:   entity.MealSourceManual,
		Calories: 620.4,
		ProteinG: 45.2,
		CarbsG:   52.0,
		FatsG:    24.1,
		LoggedAt: &ts,
	})
	if err != nil {
		t.Fatalf("logMeal error: %v", err)
	}

	_, err = logHydration.Execute(ctx, LogHydrationInput{
		UserID:   userID,
		AmountMl: 500,
		LoggedAt: &ts,
	})
	if err != nil {
		t.Fatalf("logHydration error: %v", err)
	}

	summary, err := getDaily.Execute(ctx, userID, ts, time.UTC)
	if err != nil {
		t.Fatalf("getDaily error: %v", err)
	}
	if summary.TotalCalories != 620.4 || summary.HydrationTotalMl != 500 {
		t.Fatalf("unexpected totals: %+v", summary)
	}
	if summary.HydrationTargetMl != 2800 {
		t.Fatalf("expected 80*35=2800 ml target, got %d", summary.HydrationTargetMl)
	}
}

func TestEstimateMealPhotoUseCase_Validation(t *testing.T) {
	uc := NewEstimateMealPhotoUseCase(&fakeEstimator{
		res: &entity.MealEstimate{Name: "Avena", Calories: 320},
	})
	_, err := uc.Execute(context.Background(), "image/jpeg", []byte{1, 2, 3}, strings.Repeat("a", 201))
	if !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for hint > 200 runes, got %v", err)
	}
}
