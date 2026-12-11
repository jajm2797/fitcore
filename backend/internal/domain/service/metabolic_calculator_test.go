package service_test

import (
	"errors"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
)

func TestCalculateBMI(t *testing.T) {
	calc := service.NewMetabolicCalculator()

	cases := []struct {
		name     string
		weightKg float64
		heightCm float64
		wantBMI  float64
		wantCat  entity.BMICategory
	}{
		{"underweight", 50, 175, 16.33, entity.BMICategoryUnderweight},
		{"normal lower boundary", 56.66, 175, 18.5, entity.BMICategoryNormal},
		{"normal mid", 72, 175, 23.51, entity.BMICategoryNormal},
		{"overweight", 82, 175, 26.78, entity.BMICategoryOverweight},
		{"obese", 98, 175, 32.0, entity.BMICategoryObese},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			bmi, cat, err := calc.CalculateBMI(tc.weightKg, tc.heightCm)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if bmi != tc.wantBMI || cat != tc.wantCat {
				t.Fatalf("got (%.2f, %s), want (%.2f, %s)", bmi, cat, tc.wantBMI, tc.wantCat)
			}
		})
	}

	if _, _, err := calc.CalculateBMI(0, 175); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for zero weight, got %v", err)
	}
}

func TestCalculateBMRAndTDEE(t *testing.T) {
	calc := service.NewMetabolicCalculator()

	// Male: 10*80 + 6.25*180 - 5*30 + 5 = 800 + 1125 - 150 + 5 = 1780
	bmrMale, err := calc.CalculateBMR(80, 180, 30, entity.BiologicalSexMale)
	if err != nil || bmrMale != 1780 {
		t.Fatalf("male BMR = %.2f, err = %v; want 1780", bmrMale, err)
	}

	// Female: 10*60 + 6.25*165 - 5*28 - 161 = 600 + 1031.25 - 140 - 161 = 1330.25
	bmrFemale, err := calc.CalculateBMR(60, 165, 28, entity.BiologicalSexFemale)
	if err != nil || bmrFemale != 1330.25 {
		t.Fatalf("female BMR = %.2f, err = %v; want 1330.25", bmrFemale, err)
	}

	factors := map[entity.ActivityLevel]float64{
		entity.ActivityLevelSedentary:  2136.0,  // 1780 * 1.2
		entity.ActivityLevelLight:      2447.5,  // 1780 * 1.375
		entity.ActivityLevelModerate:   2759.0,  // 1780 * 1.55
		entity.ActivityLevelActive:     3070.5,  // 1780 * 1.725
		entity.ActivityLevelVeryActive: 3382.0,  // 1780 * 1.9
	}
	for level, wantTDEE := range factors {
		got, err := calc.CalculateTDEE(bmrMale, level)
		if err != nil || got != wantTDEE {
			t.Fatalf("TDEE(%s) = %.2f, err = %v; want %.2f", level, got, err, wantTDEE)
		}
	}
}

func TestCalculateTargetsAndSafetyFloor(t *testing.T) {
	calc := service.NewMetabolicCalculator()

	calsLose, macrosLose, err := calc.CalculateTargets(2500, entity.GoalTypeLoseFat)
	if err != nil {
		t.Fatalf("unexpected err: %v", err)
	}
	if calsLose != 2050 {
		t.Fatalf("lose_fat calories = %d, want 2050", calsLose)
	}
	if macrosLose.ProteinGrams <= 0 || macrosLose.CarbsGrams <= 0 || macrosLose.FatGrams <= 0 {
		t.Fatalf("expected positive macros, got %+v", macrosLose)
	}

	calsMaint, _, err := calc.CalculateTargets(2500, entity.GoalTypeMaintain)
	if err != nil || calsMaint != 2500 {
		t.Fatalf("maintain calories = %d, err = %v; want 2500", calsMaint, err)
	}

	calsGain, _, err := calc.CalculateTargets(2500, entity.GoalTypeGainMuscle)
	if err != nil || calsGain != 2800 {
		t.Fatalf("gain_muscle calories = %d, err = %v; want 2800", calsGain, err)
	}

	// Safety floor check: 1400 - 450 = 950 -> clamped to 1200 kcal.
	calsFloor, _, err := calc.CalculateTargets(1400, entity.GoalTypeLoseFat)
	if err != nil || calsFloor != 1200 {
		t.Fatalf("safety floor calories = %d, err = %v; want 1200", calsFloor, err)
	}
}

func TestCalculateAllAndEntityValidation(t *testing.T) {
	calc := service.NewMetabolicCalculator()
	uid, _ := uuid.NewV7()
	ref := time.Date(2026, 12, 10, 12, 0, 0, 0, time.UTC)

	profile := entity.UserBiometrics{
		UserID:        uid,
		BirthDate:     time.Date(1996, 12, 15, 0, 0, 0, 0, time.UTC), // Still 29 on Dec 10, 2026
		BiologicalSex: entity.BiologicalSexMale,
		HeightCm:      180,
		ActivityLevel: entity.ActivityLevelModerate,
		GoalType:      entity.GoalTypeLoseFat,
	}
	if err := profile.Validate(ref); err != nil {
		t.Fatalf("valid profile failed validation: %v", err)
	}

	metrics, err := calc.CalculateAll(profile, 80, ref)
	if err != nil {
		t.Fatalf("CalculateAll failed: %v", err)
	}
	if metrics.AgeYears != 29 {
		t.Fatalf("age = %d, want 29", metrics.AgeYears)
	}
	// BMR: 10*80 + 6.25*180 - 5*29 + 5 = 1785; TDEE: 1785 * 1.55 = 2766.75; Target: 2317
	if metrics.BMR != 1785 || metrics.TDEE != 2766.75 || metrics.TargetCalories != 2317 {
		t.Fatalf("unexpected metrics: %+v", metrics)
	}
}
