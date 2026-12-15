package entity

import (
	"errors"
	"math"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

func TestHealthDailyMetric_ValidateRejectsNaNAndInf(t *testing.T) {
	now := time.Date(2026, 12, 14, 12, 0, 0, 0, time.UTC)
	userID, _ := uuid.NewV7()

	cases := []struct {
		name string
		val  float64
	}{
		{name: "NaN", val: math.NaN()},
		{name: "+Inf", val: math.Inf(1)},
		{name: "-Inf", val: math.Inf(-1)},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			m := HealthDailyMetric{
				UserID:         userID,
				MetricDate:     "2026-12-14",
				Steps:          5000,
				ActiveCalories: tc.val,
			}
			if err := m.Validate(now); !errors.Is(err, domain.ErrValidation) {
				t.Fatalf("expected ErrValidation for %s, got %v", tc.name, err)
			}
		})
	}
}
