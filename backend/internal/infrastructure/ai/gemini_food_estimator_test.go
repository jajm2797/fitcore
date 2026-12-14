package ai

import (
	"context"
	"errors"
	"testing"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

func TestGeminiFoodEstimator_MissingAPIKey(t *testing.T) {
	est := NewGeminiFoodEstimator("", "")
	_, err := est.EstimateFromImage(context.Background(), "image/jpeg", []byte{0xFF, 0xD8, 0xFF}, "")
	if !errors.Is(err, domain.ErrAIServiceUnavailable) {
		t.Fatalf("expected ErrAIServiceUnavailable, got %v", err)
	}
}

func TestParseAndClampEstimate(t *testing.T) {
	raw := `{
		"name": "Pechuga de pollo con arroz",
		"calories": 15000.5,
		"protein_g": -5,
		"carbs_g": 65.44,
		"fats_g": 12.36,
		"confidence": "HIGH",
		"notes": "200g pollo, 150g arroz"
	}`

	est, err := parseAndClampEstimate(raw)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if est.Calories != 10000 {
		t.Fatalf("expected clamped calories 10000, got %v", est.Calories)
	}
	if est.ProteinG != 0 {
		t.Fatalf("expected clamped protein 0, got %v", est.ProteinG)
	}
	if est.CarbsG != 65.4 {
		t.Fatalf("expected rounded carbs 65.4, got %v", est.CarbsG)
	}
	if est.FatsG != 12.4 {
		t.Fatalf("expected rounded fats 12.4, got %v", est.FatsG)
	}
	if est.Confidence != "high" {
		t.Fatalf("expected confidence high, got %q", est.Confidence)
	}
}
