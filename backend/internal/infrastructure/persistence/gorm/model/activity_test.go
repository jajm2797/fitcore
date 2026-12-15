package model

import (
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestActivityLogModel_MappingAndUUIDv7(t *testing.T) {
	now := time.Now().UTC().Truncate(time.Second)
	notes := "Zone 2 intervals"
	src := &entity.ActivityLog{
		UserID:          uuid.New(),
		ActivityType:    entity.ActivityTypeCardio,
		Title:           "Spinning session",
		DurationMinutes: 45,
		CaloriesBurned:  420.5,
		Notes:           &notes,
		PerformedAt:     now,
		CreatedAt:       now,
	}

	var m ActivityLogModel
	m.FromDomain(src)
	if err := m.BeforeCreate(nil); err != nil {
		t.Fatalf("BeforeCreate error: %v", err)
	}
	if m.ID.Version() != 7 {
		t.Fatalf("expected UUIDv7, got version %d", m.ID.Version())
	}

	roundtrip := m.ToDomain()
	if roundtrip.Title != src.Title ||
		roundtrip.DurationMinutes != src.DurationMinutes ||
		roundtrip.CaloriesBurned != src.CaloriesBurned ||
		roundtrip.ActivityType != src.ActivityType {
		t.Fatalf("roundtrip mismatch: %+v", roundtrip)
	}
}
