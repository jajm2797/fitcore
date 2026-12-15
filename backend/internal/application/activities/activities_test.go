package activities

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

type fakeActivityRepo struct {
	items []entity.ActivityLog
}

func (f *fakeActivityRepo) Create(_ context.Context, entry *entity.ActivityLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	f.items = append(f.items, *entry)
	return nil
}

func (f *fakeActivityRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.ActivityLog, error) {
	var out []entity.ActivityLog
	for _, it := range f.items {
		if it.UserID == userID && !it.PerformedAt.Before(start) && it.PerformedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

func (f *fakeActivityRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, it := range f.items {
		if it.ID == id && it.UserID == userID {
			f.items = append(f.items[:i], f.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrActivityLogNotFound
}

func TestLogGetDailyAndDeleteActivity(t *testing.T) {
	ctx := context.Background()
	userID := uuid.New()
	otherUser := uuid.New()
	repo := &fakeActivityRepo{}

	logUC := NewLogActivityUseCase(repo)
	getUC := NewGetDailyActivitiesUseCase(repo)
	delUC := NewDeleteActivityUseCase(repo)

	loc, err := time.LoadLocation("America/Caracas")
	if err != nil {
		t.Fatalf("LoadLocation failed: %v", err)
	}

	// 2026-12-14 21:30 America/Caracas == 2026-12-15 01:30 UTC
	ts := time.Date(2026, 12, 14, 21, 30, 0, 0, loc)
	created, err := logUC.Execute(ctx, LogActivityInput{
		UserID:          userID,
		ActivityType:    entity.ActivityTypeStrength,
		Title:           "Upper Body",
		DurationMinutes: 50,
		CaloriesBurned:  320.5,
		PerformedAt:     &ts,
	})
	if err != nil {
		t.Fatalf("log activity failed: %v", err)
	}

	// Querying 2026-12-14 in America/Caracas must find the activity.
	summary, err := getUC.Execute(ctx, userID, ts, loc)
	if err != nil {
		t.Fatalf("get daily failed: %v", err)
	}
	if summary.Date != "2026-12-14" || len(summary.Activities) != 1 || summary.TotalCaloriesBurned != 320.5 || summary.TotalDurationMinutes != 50 {
		t.Fatalf("unexpected local summary: %+v", summary)
	}

	// Querying 2026-12-14 in UTC must NOT include 2026-12-15 01:30 UTC.
	utcSummary, err := getUC.Execute(ctx, userID, time.Date(2026, 12, 14, 0, 0, 0, 0, time.UTC), time.UTC)
	if err != nil {
		t.Fatalf("get daily utc failed: %v", err)
	}
	if len(utcSummary.Activities) != 0 {
		t.Fatalf("expected 0 activities in UTC 2026-12-14, got %d", len(utcSummary.Activities))
	}

	// Cross-user delete must return ErrActivityLogNotFound.
	if err := delUC.Execute(ctx, otherUser, created.ID); !errors.Is(err, domain.ErrActivityLogNotFound) {
		t.Fatalf("expected ErrActivityLogNotFound, got %v", err)
	}

	// Owner delete succeeds.
	if err := delUC.Execute(ctx, userID, created.ID); err != nil {
		t.Fatalf("owner delete failed: %v", err)
	}
}
