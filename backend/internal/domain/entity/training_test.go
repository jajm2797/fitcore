package entity_test

import (
	"math"
	"strings"
	"testing"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestConvertWeight(t *testing.T) {
	lb, err := entity.ConvertWeight(100, entity.WeightUnitKg, entity.WeightUnitLb)
	if err != nil {
		t.Fatalf("unexpected err: %v", err)
	}
	if math.Abs(lb-220.46) > 0.01 {
		t.Fatalf("100 kg = %v lb, want ~220.46", lb)
	}

	kg, err := entity.ConvertWeight(220.46, entity.WeightUnitLb, entity.WeightUnitKg)
	if err != nil {
		t.Fatalf("unexpected err: %v", err)
	}
	if math.Abs(kg-100.0) > 0.02 {
		t.Fatalf("220.46 lb = %v kg, want ~100.0", kg)
	}

	same, err := entity.ConvertWeight(82.5, entity.WeightUnitKg, entity.WeightUnitKg)
	if err != nil || same != 82.5 {
		t.Fatalf("same unit = %v, %v", same, err)
	}

	if _, err := entity.ConvertWeight(10, "oz", entity.WeightUnitKg); err == nil {
		t.Fatal("expected error for invalid unit")
	}
}

func TestEstimateSpinningCalories(t *testing.T) {
	low := entity.EstimateSpinningCalories(75, 45, 3, nil)
	high := entity.EstimateSpinningCalories(75, 45, 8, nil)
	if low <= 0 || high <= low {
		t.Fatalf("expected high (%v) > low (%v) > 0", high, low)
	}

	hr := 165
	withHighHR := entity.EstimateSpinningCalories(75, 45, 5, &hr)
	withoutHR := entity.EstimateSpinningCalories(75, 45, 5, nil)
	if withHighHR <= withoutHR {
		t.Fatalf("expected high HR (%v) > no HR (%v)", withHighHR, withoutHR)
	}

	fallbackWeight := entity.EstimateSpinningCalories(0, 30, 5, nil)
	if fallbackWeight <= 0 {
		t.Fatalf("expected positive calories with default weight, got %v", fallbackWeight)
	}
}

func TestTrainingEntityUTF8Validation(t *testing.T) {
	// 160 multibyte runes must pass; 161 must fail.
	okName := strings.Repeat("á", 160)
	ex := entity.Exercise{Name: okName, MuscleGroup: entity.MuscleGroupChest}
	if err := ex.Validate(); err != nil {
		t.Fatalf("160 runes failed: %v", err)
	}

	badName := strings.Repeat("á", 161)
	exBad := entity.Exercise{Name: badName, MuscleGroup: entity.MuscleGroupChest}
	if err := exBad.Validate(); err == nil {
		t.Fatal("161 runes should fail validation")
	}

	set := entity.WorkoutSet{
		SessionID:   uuid.New(),
		ExerciseID:  uuid.New(),
		SetNumber:   1,
		Reps:        10,
		WeightValue: 80,
		WeightUnit:  entity.WeightUnitKg,
	}
	if err := set.Validate(); err != nil {
		t.Fatalf("valid set failed: %v", err)
	}
}
