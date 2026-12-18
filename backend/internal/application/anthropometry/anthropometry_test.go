package anthropometry_test

import (
	"context"
	"errors"
	"sort"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/anthropometry"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

type fakeBiometricsRepo struct {
	items map[uuid.UUID]entity.UserBiometrics
}

func newFakeBiometricsRepo() *fakeBiometricsRepo {
	return &fakeBiometricsRepo{items: make(map[uuid.UUID]entity.UserBiometrics)}
}

func (f *fakeBiometricsRepo) Upsert(_ context.Context, b *entity.UserBiometrics) error {
	if existing, ok := f.items[b.UserID]; ok {
		b.ID = existing.ID
		b.CreatedAt = existing.CreatedAt
	} else {
		id, _ := uuid.NewV7()
		b.ID = id
		b.CreatedAt = time.Now().UTC()
	}
	f.items[b.UserID] = *b
	return nil
}

func (f *fakeBiometricsRepo) FindByUserID(_ context.Context, userID uuid.UUID) (*entity.UserBiometrics, error) {
	b, ok := f.items[userID]
	if !ok {
		return nil, domain.ErrBiometricsNotFound
	}
	cp := b
	return &cp, nil
}

type fakeWeightLogRepo struct {
	items []entity.WeightLog
}

func (f *fakeWeightLogRepo) Create(_ context.Context, w *entity.WeightLog) error {
	id, _ := uuid.NewV7()
	w.ID = id
	f.items = append(f.items, *w)
	return nil
}

func (f *fakeWeightLogRepo) FindLatestByUserID(_ context.Context, userID uuid.UUID) (*entity.WeightLog, error) {
	var matching []entity.WeightLog
	for _, it := range f.items {
		if it.UserID == userID {
			matching = append(matching, it)
		}
	}
	if len(matching) == 0 {
		return nil, domain.ErrWeightLogNotFound
	}
	sort.Slice(matching, func(i, j int) bool {
		return matching[i].RecordedAt.After(matching[j].RecordedAt)
	})
	latest := matching[0]
	return &latest, nil
}

func (f *fakeWeightLogRepo) ListByUserID(_ context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, error) {
	var matching []entity.WeightLog
	for _, it := range f.items {
		if it.UserID == userID {
			matching = append(matching, it)
		}
	}
	sort.Slice(matching, func(i, j int) bool {
		return matching[i].RecordedAt.After(matching[j].RecordedAt)
	})
	if offset >= len(matching) {
		return []entity.WeightLog{}, nil
	}
	end := offset + limit
	if end > len(matching) {
		end = len(matching)
	}
	return matching[offset:end], nil
}

func (f *fakeWeightLogRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.WeightLog, error) {
	var matching []entity.WeightLog
	for _, it := range f.items {
		if it.UserID == userID && !it.RecordedAt.Before(start) && it.RecordedAt.Before(end) {
			matching = append(matching, it)
		}
	}
	sort.Slice(matching, func(i, j int) bool {
		return matching[i].RecordedAt.Before(matching[j].RecordedAt)
	})
	return matching, nil
}

func TestAnthropometryUseCases(t *testing.T) {
	ctx := context.Background()
	bioRepo := newFakeBiometricsRepo()
	weightRepo := &fakeWeightLogRepo{}
	calc := service.NewMetabolicCalculator()

	upsertUC := anthropometry.NewUpsertBiometricProfileUseCase(bioRepo, weightRepo, calc)
	summaryUC := anthropometry.NewGetBiometricSummaryUseCase(bioRepo, weightRepo, calc)
	logWeightUC := anthropometry.NewLogWeightUseCase(weightRepo)
	listWeightsUC := anthropometry.NewListWeightLogsUseCase(weightRepo)

	uid, _ := uuid.NewV7()

	// Summary before onboarding must return ErrBiometricsNotFound.
	if _, err := summaryUC.Execute(ctx, uid); !errors.Is(err, domain.ErrBiometricsNotFound) {
		t.Fatalf("expected ErrBiometricsNotFound, got %v", err)
	}

	// Invalid profile input must return ErrValidation.
	_, err := upsertUC.Execute(ctx, anthropometry.UpsertProfileInput{
		UserID:        uid,
		BirthDate:     time.Date(2020, 1, 1, 0, 0, 0, 0, time.UTC), // too young (<13)
		BiologicalSex: entity.BiologicalSexMale,
		HeightCm:      175,
		ActivityLevel: entity.ActivityLevelModerate,
		GoalType:      entity.GoalTypeMaintain,
	})
	if !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for underage user, got %v", err)
	}

	// Birth year 2013 (age >= 13) must be accepted.
	teenUID, _ := uuid.NewV7()
	teenRes, err := upsertUC.Execute(ctx, anthropometry.UpsertProfileInput{
		UserID:        teenUID,
		BirthDate:     time.Date(2013, 6, 1, 0, 0, 0, 0, time.UTC),
		BiologicalSex: entity.BiologicalSexFemale,
		HeightCm:      158,
		ActivityLevel: entity.ActivityLevelModerate,
		GoalType:      entity.GoalTypeMaintain,
	})
	if err != nil || teenRes.Profile == nil {
		t.Fatalf("expected 2013 birth year (13y) to be accepted, got err=%v", err)
	}

	// Valid upsert with initial weight creates profile + weight + metabolic metrics.
	initialWeight := 78.5
	upserted, err := upsertUC.Execute(ctx, anthropometry.UpsertProfileInput{
		UserID:          uid,
		BirthDate:       time.Date(1996, 4, 10, 0, 0, 0, 0, time.UTC),
		BiologicalSex:   entity.BiologicalSexMale,
		HeightCm:        178,
		ActivityLevel:   entity.ActivityLevelModerate,
		GoalType:        entity.GoalTypeLoseFat,
		InitialWeightKg: &initialWeight,
	})
	if err != nil {
		t.Fatalf("upsert failed: %v", err)
	}
	if upserted.Profile == nil || upserted.LatestWeight == nil || upserted.Metrics == nil {
		t.Fatalf("incomplete summary after upsert: %+v", upserted)
	}
	firstProfileID := upserted.Profile.ID

	// Subsequent upsert without weight preserves profile ID and computes against latest weight.
	updated, err := upsertUC.Execute(ctx, anthropometry.UpsertProfileInput{
		UserID:        uid,
		BirthDate:     time.Date(1996, 4, 10, 0, 0, 0, 0, time.UTC),
		BiologicalSex: entity.BiologicalSexMale,
		HeightCm:      178,
		ActivityLevel: entity.ActivityLevelActive,
		GoalType:      entity.GoalTypeGainMuscle,
	})
	if err != nil {
		t.Fatalf("second upsert failed: %v", err)
	}
	if updated.Profile.ID != firstProfileID {
		t.Fatalf("profile ID changed on upsert: got %s, want %s", updated.Profile.ID, firstProfileID)
	}
	if updated.Metrics.TargetCalories <= upserted.Metrics.TargetCalories {
		t.Fatalf("expected higher calories for active/gain_muscle")
	}

	// Log a newer weight entry and verify summary reflects it.
	later := time.Now().UTC().Add(time.Hour)
	fat := 16.4
	logged, err := logWeightUC.Execute(ctx, anthropometry.LogWeightInput{
		UserID:     uid,
		WeightKg:   76.0,
		BodyFatPct: &fat,
		RecordedAt: &later,
	})
	if err != nil || logged.WeightKg != 76.0 {
		t.Fatalf("log weight failed: %+v, err=%v", logged, err)
	}

	summary, err := summaryUC.Execute(ctx, uid)
	if err != nil {
		t.Fatalf("get summary failed: %v", err)
	}
	if summary.LatestWeight.WeightKg != 76.0 {
		t.Fatalf("latest weight = %.2f, want 76.0", summary.LatestWeight.WeightKg)
	}

	items, limit, offset, err := listWeightsUC.Execute(ctx, uid, 0, -5)
	if err != nil {
		t.Fatalf("list weights failed: %v", err)
	}
	if len(items) != 2 || limit != anthropometry.DefaultWeightListLimit || offset != 0 {
		t.Fatalf("unexpected list output: len=%d limit=%d offset=%d", len(items), limit, offset)
	}
	if items[0].WeightKg != 76.0 || items[1].WeightKg != 78.5 {
		t.Fatalf("items not ordered DESC by recorded_at: %+v", items)
	}
}
