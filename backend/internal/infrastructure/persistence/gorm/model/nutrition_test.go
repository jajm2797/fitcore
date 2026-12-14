package model

import (
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestMealLogModel_MappingAndUUIDv7(t *testing.T) {
	now := time.Now().UTC().Truncate(time.Second)
	notes := "Con aceite de oliva"
	src := &entity.MealLog{
		UserID:    uuid.New(),
		MealType:  entity.MealTypeLunch,
		Name:      "Ensalada con pollo",
		Source:    entity.MealSourceManual,
		Calories:  450.5,
		ProteinG:  38.0,
		CarbsG:    24.5,
		FatsG:     19.0,
		Notes:     &notes,
		LoggedAt:  now,
		CreatedAt: now,
	}

	var m MealLogModel
	m.FromDomain(src)
	if err := m.BeforeCreate(nil); err != nil {
		t.Fatalf("BeforeCreate error: %v", err)
	}
	if m.ID.Version() != 7 {
		t.Fatalf("expected UUIDv7, got version %d", m.ID.Version())
	}

	roundtrip := m.ToDomain()
	if roundtrip.Name != src.Name || roundtrip.Calories != src.Calories || roundtrip.MealType != src.MealType {
		t.Fatalf("roundtrip mismatch: %+v", roundtrip)
	}
}

func TestHydrationLogModel_MappingAndUUIDv7(t *testing.T) {
	now := time.Now().UTC().Truncate(time.Second)
	src := &entity.HydrationLog{
		UserID:    uuid.New(),
		AmountMl:  500,
		LoggedAt:  now,
		CreatedAt: now,
	}

	var m HydrationLogModel
	m.FromDomain(src)
	if err := m.BeforeCreate(nil); err != nil {
		t.Fatalf("BeforeCreate error: %v", err)
	}
	if m.ID.Version() != 7 {
		t.Fatalf("expected UUIDv7, got version %d", m.ID.Version())
	}

	roundtrip := m.ToDomain()
	if roundtrip.AmountMl != src.AmountMl || roundtrip.UserID != src.UserID {
		t.Fatalf("roundtrip mismatch: %+v", roundtrip)
	}
}
