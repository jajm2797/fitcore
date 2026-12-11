package model_test

import (
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

func TestBiometricsModelMappersAndUUIDv7(t *testing.T) {
	uid, _ := uuid.NewV7()
	dob := time.Date(1995, 8, 12, 0, 0, 0, 0, time.UTC)

	domainBio := &entity.UserBiometrics{
		UserID:        uid,
		BirthDate:     dob,
		BiologicalSex: entity.BiologicalSexFemale,
		HeightCm:      166.5,
		ActivityLevel: entity.ActivityLevelActive,
		GoalType:      entity.GoalTypeMaintain,
	}

	var bioModel model.UserBiometricsModel
	bioModel.FromDomain(domainBio)
	if err := bioModel.BeforeCreate(nil); err != nil {
		t.Fatalf("BeforeCreate failed: %v", err)
	}
	if bioModel.ID.Version() != 7 {
		t.Fatalf("expected UUIDv7, got version %d", bioModel.ID.Version())
	}

	roundTripBio := bioModel.ToDomain()
	if roundTripBio.UserID != uid || roundTripBio.BiologicalSex != entity.BiologicalSexFemale || roundTripBio.HeightCm != 166.5 {
		t.Fatalf("unexpected round-trip biometrics: %+v", roundTripBio)
	}

	fat := 21.4
	waist := 70.0
	note := "Baseline"
	domainWeight := &entity.WeightLog{
		UserID:     uid,
		WeightKg:   61.2,
		BodyFatPct: &fat,
		WaistCm:    &waist,
		Notes:      &note,
		RecordedAt: time.Now().UTC(),
	}

	var weightModel model.WeightLogModel
	weightModel.FromDomain(domainWeight)
	if err := weightModel.BeforeCreate(nil); err != nil {
		t.Fatalf("BeforeCreate failed: %v", err)
	}
	if weightModel.ID.Version() != 7 {
		t.Fatalf("expected UUIDv7 on WeightLogModel, got version %d", weightModel.ID.Version())
	}

	roundTripWeight := weightModel.ToDomain()
	if roundTripWeight.WeightKg != 61.2 || *roundTripWeight.BodyFatPct != 21.4 || *roundTripWeight.Notes != "Baseline" {
		t.Fatalf("unexpected round-trip weight log: %+v", roundTripWeight)
	}
}
