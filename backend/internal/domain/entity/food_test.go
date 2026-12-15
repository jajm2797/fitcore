package entity_test

import (
	"errors"
	"math"
	"strings"
	"testing"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestFoodCalculateForGrams(t *testing.T) {
	food := entity.Food{
		Name:            "Pechuga de pollo a la plancha",
		CaloriesPer100g: 165,
		ProteinPer100g:  31,
		CarbsPer100g:    0,
		FatPer100g:      3.6,
		Source:          entity.FoodSourceCatalog,
	}

	got, err := food.CalculateForGrams(150)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got.Grams != 150 || got.Calories != 247.5 || got.ProteinG != 46.5 || got.CarbsG != 0 || got.FatsG != 5.4 {
		t.Fatalf("unexpected portion macros: %+v", got)
	}

	for _, bad := range []float64{0, -10, 5000.1, math.NaN(), math.Inf(1)} {
		if _, err := food.CalculateForGrams(bad); !errors.Is(err, domain.ErrValidation) {
			t.Fatalf("grams=%v expected ErrValidation, got %v", bad, err)
		}
	}
}

func TestFoodValidate(t *testing.T) {
	uid := uuid.New()
	longName := strings.Repeat("á", entity.MaxFoodNameRunes+1)

	valid := entity.Food{
		UserID:          &uid,
		Name:            "  Arepa de maíz  ",
		CaloriesPer100g: 218,
		ProteinPer100g:  4.9,
		CarbsPer100g:    44.5,
		FatPer100g:      2.1,
		Source:          entity.FoodSourceCustom,
	}
	if err := valid.Validate(); err != nil {
		t.Fatalf("expected valid food, got %v", err)
	}
	if valid.Name != "Arepa de maíz" {
		t.Fatalf("expected trimmed name, got %q", valid.Name)
	}

	tooLong := valid
	tooLong.Name = longName
	if err := tooLong.Validate(); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for >160 runes, got %v", err)
	}

	missingUser := valid
	missingUser.UserID = nil
	if err := missingUser.Validate(); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for custom food without user_id, got %v", err)
	}
}

func TestWaterReminderValidate(t *testing.T) {
	uid := uuid.New()
	def := entity.DefaultWaterReminder(uid)
	if err := def.Validate(); err != nil {
		t.Fatalf("expected default reminder to validate, got %v", err)
	}

	badInterval := def
	badInterval.IntervalMinutes = 15
	if err := badInterval.Validate(); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for invalid interval, got %v", err)
	}

	badWindow := def
	badWindow.EndMinute = def.StartMinute
	if err := badWindow.Validate(); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation when end <= start, got %v", err)
	}
}
