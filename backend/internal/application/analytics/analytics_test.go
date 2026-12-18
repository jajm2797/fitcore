package analytics

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

type fakeBiometricsRepo struct {
	bio *entity.UserBiometrics
}

func (f *fakeBiometricsRepo) Upsert(_ context.Context, _ *entity.UserBiometrics) error { return nil }
func (f *fakeBiometricsRepo) FindByUserID(_ context.Context, _ uuid.UUID) (*entity.UserBiometrics, error) {
	if f.bio == nil {
		return nil, domain.ErrBiometricsNotFound
	}
	return f.bio, nil
}

type fakeWeightRepo struct {
	items []entity.WeightLog
}

func (f *fakeWeightRepo) Create(_ context.Context, _ *entity.WeightLog) error { return nil }
func (f *fakeWeightRepo) FindLatestByUserID(_ context.Context, _ uuid.UUID) (*entity.WeightLog, error) {
	if len(f.items) == 0 {
		return nil, domain.ErrWeightLogNotFound
	}
	last := f.items[len(f.items)-1]
	return &last, nil
}
func (f *fakeWeightRepo) ListByUserID(_ context.Context, _ uuid.UUID, _, _ int) ([]entity.WeightLog, error) {
	return f.items, nil
}
func (f *fakeWeightRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.WeightLog, error) {
	var out []entity.WeightLog
	for _, it := range f.items {
		if it.UserID == userID && !it.RecordedAt.Before(start) && it.RecordedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

type fakeMealRepo struct {
	items []entity.MealLog
}

func (f *fakeMealRepo) Create(_ context.Context, _ *entity.MealLog) error { return nil }
func (f *fakeMealRepo) CreateBatch(_ context.Context, _ []entity.MealLog) error { return nil }
func (f *fakeMealRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.MealLog, error) {
	var out []entity.MealLog
	for _, it := range f.items {
		if it.UserID == userID && !it.LoggedAt.Before(start) && it.LoggedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}
func (f *fakeMealRepo) DeleteByIDAndUser(_ context.Context, _, _ uuid.UUID) error { return nil }

type fakeActivityRepo struct {
	items []entity.ActivityLog
}

func (f *fakeActivityRepo) Create(_ context.Context, _ *entity.ActivityLog) error { return nil }
func (f *fakeActivityRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.ActivityLog, error) {
	var out []entity.ActivityLog
	for _, it := range f.items {
		if it.UserID == userID && !it.PerformedAt.Before(start) && it.PerformedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}
func (f *fakeActivityRepo) DeleteByIDAndUser(_ context.Context, _, _ uuid.UUID) error { return nil }

func TestGetProgressAnalytics_WindowAndData(t *testing.T) {
	ctx := context.Background()
	userID := uuid.New()
	loc, _ := time.LoadLocation("America/Caracas")
	nowLocal := time.Now().In(loc)

	bioRepo := &fakeBiometricsRepo{
		bio: &entity.UserBiometrics{
			UserID:        userID,
			BirthDate:     time.Date(1995, 5, 10, 0, 0, 0, 0, time.UTC),
			BiologicalSex: entity.BiologicalSexMale,
			HeightCm:      178,
			ActivityLevel: entity.ActivityLevelModerate,
			GoalType:      entity.GoalTypeLoseFat,
		},
	}
	weightRepo := &fakeWeightRepo{
		items: []entity.WeightLog{
			{UserID: userID, WeightKg: 82.0, RecordedAt: nowLocal.AddDate(0, 0, -2)},
			{UserID: userID, WeightKg: 81.4, RecordedAt: nowLocal},
		},
	}
	mealRepo := &fakeMealRepo{
		items: []entity.MealLog{
			{UserID: userID, Calories: 1850, LoggedAt: nowLocal},
		},
	}
	activityRepo := &fakeActivityRepo{
		items: []entity.ActivityLog{
			{UserID: userID, CaloriesBurned: 410, PerformedAt: nowLocal},
		},
	}

	uc := NewGetProgressAnalyticsUseCase(bioRepo, weightRepo, mealRepo, activityRepo, service.NewMetabolicCalculator())

	if _, err := uc.Execute(ctx, userID, 10, loc); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected validation error for days=10, got %v", err)
	}

	res, err := uc.Execute(ctx, userID, 7, loc)
	if err != nil {
		t.Fatalf("Execute failed: %v", err)
	}
	if res.Days != 7 || res.Timezone != "America/Caracas" {
		t.Fatalf("unexpected metadata: %+v", res)
	}
	if len(res.WeightTrend) != 2 || res.WeightTrend[0].BMI == nil {
		t.Fatalf("expected 2 weight trend points with BMI, got %+v", res.WeightTrend)
	}
	if len(res.CalorieSeries) != 7 {
		t.Fatalf("expected 7 daily calorie points, got %d", len(res.CalorieSeries))
	}
	last := res.CalorieSeries[len(res.CalorieSeries)-1]
	if last.CaloriesConsumed != 1850 || last.CaloriesBurned != 410 || last.CaloriesTarget <= 0 {
		t.Fatalf("unexpected today calorie adherence: %+v", last)
	}
}
