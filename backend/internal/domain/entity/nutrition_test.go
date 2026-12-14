package entity

import (
	"strings"
	"testing"

	"github.com/google/uuid"
)

func TestComputeHydrationTargetMl(t *testing.T) {
	w30 := 30.0
	w70 := 70.0
	w180 := 180.0
	w0 := 0.0

	if got := ComputeHydrationTargetMl(nil); got != DefaultHydrationTargetMl {
		t.Fatalf("nil weight: got %d, want %d", got, DefaultHydrationTargetMl)
	}
	if got := ComputeHydrationTargetMl(&w0); got != DefaultHydrationTargetMl {
		t.Fatalf("zero weight: got %d, want %d", got, DefaultHydrationTargetMl)
	}
	if got := ComputeHydrationTargetMl(&w30); got != MinHydrationTargetMl {
		t.Fatalf("30kg: got %d, want %d", got, MinHydrationTargetMl)
	}
	if got := ComputeHydrationTargetMl(&w70); got != 2450 {
		t.Fatalf("70kg: got %d, want 2450", got)
	}
	if got := ComputeHydrationTargetMl(&w180); got != MaxHydrationTargetMl {
		t.Fatalf("180kg: got %d, want %d", got, MaxHydrationTargetMl)
	}
}

func TestMealLogValidate(t *testing.T) {
	uid := uuid.New()
	valid := MealLog{
		UserID:   uid,
		MealType: MealTypeLunch,
		Name:     "Pollo con arroz",
		Source:   MealSourceManual,
		Calories: 540,
		ProteinG: 42,
		CarbsG:   60,
		FatsG:    12,
	}
	if err := valid.Validate(); err != nil {
		t.Fatalf("expected valid meal, got %v", err)
	}

	// Multibyte UTF-8 runes: 160 'á' runes should be allowed; 161 should fail.
	okName := strings.Repeat("á", MaxMealNameRunes)
	m := valid
	m.Name = okName
	if err := m.Validate(); err != nil {
		t.Fatalf("expected 160-rune UTF-8 name to pass, got %v", err)
	}

	tooLongName := strings.Repeat("á", MaxMealNameRunes+1)
	m.Name = tooLongName
	if err := m.Validate(); err == nil {
		t.Fatalf("expected 161-rune name to fail")
	}

	m = valid
	m.Calories = -1
	if err := m.Validate(); err == nil {
		t.Fatalf("expected negative calories to fail")
	}
}

func TestHydrationLogValidate(t *testing.T) {
	uid := uuid.New()
	h := HydrationLog{UserID: uid, AmountMl: 250}
	if err := h.Validate(); err != nil {
		t.Fatalf("expected valid hydration log, got %v", err)
	}

	h.AmountMl = 0
	if err := h.Validate(); err == nil {
		t.Fatalf("expected 0 ml to fail")
	}

	h.AmountMl = 5001
	if err := h.Validate(); err == nil {
		t.Fatalf("expected 5001 ml to fail")
	}
}
