package service

import (
	"testing"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestAdherenceEvaluator_PlateauTriggered(t *testing.T) {
	loc := time.UTC
	now := time.Date(2026, 12, 14, 15, 0, 0, 0, loc)
	eval := NewAdherenceEvaluator()

	var meals []entity.MealLog
	var hydration []entity.HydrationLog
	for d := 0; d < 7; d++ {
		ts := now.AddDate(0, 0, -d)
		meals = append(meals, entity.MealLog{Calories: 2000, LoggedAt: ts})
		hydration = append(hydration, entity.HydrationLog{AmountMl: 2500, LoggedAt: ts})
	}

	// 14 days of weight logs: prior 7 days avg 80.0, recent 7 days avg 79.9 (delta = -0.1 within [-0.2, 0.2]).
	weights := []entity.WeightLog{
		{WeightKg: 80.0, RecordedAt: now.AddDate(0, 0, -13)},
		{WeightKg: 80.0, RecordedAt: now.AddDate(0, 0, -9)},
		{WeightKg: 79.9, RecordedAt: now.AddDate(0, 0, -3)},
		{WeightKg: 79.9, RecordedAt: now},
	}

	finished := now.AddDate(0, 0, -1)
	report := eval.Evaluate(AdherenceInput{
		NowLocal:          now,
		Location:          loc,
		CaloriesTarget:    2000,
		HydrationTargetMl: 2500,
		MealLogs:          meals,
		HydrationLogs:     hydration,
		Routines: []entity.WeeklyRoutine{
			{Weekday: 1, IncludeDailySpinning: true},
			{Weekday: 3, IncludeDailySpinning: true},
		},
		WorkoutSessions: []entity.WorkoutSession{
			{StartedAt: now.AddDate(0, 0, -2), FinishedAt: &finished},
		},
		WeightLogs: weights,
	})

	if report.CalorieAdherencePct != 100 {
		t.Fatalf("expected 100%% calorie adherence, got %.1f", report.CalorieAdherencePct)
	}
	if report.HydrationAdherencePct != 100 {
		t.Fatalf("expected 100%% hydration adherence, got %.1f", report.HydrationAdherencePct)
	}
	if report.TrainingSessionsCompleted != 1 || report.TrainingSessionsPlanned != 2 {
		t.Fatalf("unexpected training counts: completed=%d planned=%d", report.TrainingSessionsCompleted, report.TrainingSessionsPlanned)
	}
	if !report.Plateau.Triggered || report.Plateau.Status != "plateau" {
		t.Fatalf("expected plateau triggered, got %+v", report.Plateau)
	}
	if report.Plateau.WeightDeltaKg == nil || *report.Plateau.WeightDeltaKg != -0.1 {
		t.Fatalf("expected delta -0.1, got %v", report.Plateau.WeightDeltaKg)
	}
}

func TestAdherenceEvaluator_NoPlateauWhenAdherenceLowOrInsufficientHistory(t *testing.T) {
	loc := time.UTC
	now := time.Date(2026, 12, 14, 15, 0, 0, 0, loc)
	eval := NewAdherenceEvaluator()

	// Case 1: Only 10 days of weight history -> insufficient_data.
	r1 := eval.Evaluate(AdherenceInput{
		NowLocal:          now,
		Location:          loc,
		CaloriesTarget:    2000,
		HydrationTargetMl: 2500,
		MealLogs: []entity.MealLog{
			{Calories: 2000, LoggedAt: now},
		},
		WeightLogs: []entity.WeightLog{
			{WeightKg: 80.0, RecordedAt: now.AddDate(0, 0, -9)},
			{WeightKg: 80.0, RecordedAt: now},
		},
	})
	if r1.Plateau.Triggered || r1.Plateau.Status != "insufficient_data" {
		t.Fatalf("expected insufficient_data, got %+v", r1.Plateau)
	}

	// Case 2: 14 days history, delta = 0.0, but calorie adherence < 75% (only 2/7 days logged) -> on_track (no plateau).
	r2 := eval.Evaluate(AdherenceInput{
		NowLocal:          now,
		Location:          loc,
		CaloriesTarget:    2000,
		HydrationTargetMl: 2500,
		MealLogs: []entity.MealLog{
			{Calories: 2000, LoggedAt: now},
			{Calories: 2000, LoggedAt: now.AddDate(0, 0, -1)},
		},
		WeightLogs: []entity.WeightLog{
			{WeightKg: 80.0, RecordedAt: now.AddDate(0, 0, -13)},
			{WeightKg: 80.0, RecordedAt: now},
		},
	})
	if r2.Plateau.Triggered || r2.Plateau.Status != "on_track" {
		t.Fatalf("expected on_track when adherence < 75%%, got %+v", r2.Plateau)
	}
	if r2.CalorieAdvisory != nil {
		t.Fatalf("expected nil advisory when on_track, got %+v", r2.CalorieAdvisory)
	}

	// Excessive loss (> 1.0 kg/week) over 14 days triggers advisory without mutating anything.
	r3 := eval.Evaluate(AdherenceInput{
		NowLocal: now,
		Location: time.UTC,
		WeightLogs: []entity.WeightLog{
			{WeightKg: 82.0, RecordedAt: now.AddDate(0, 0, -13)},
			{WeightKg: 80.5, RecordedAt: now},
		},
	})
	if r3.CalorieAdvisory == nil || !r3.CalorieAdvisory.ShouldReview || r3.CalorieAdvisory.Reason != "excessive_loss" {
		t.Fatalf("expected excessive_loss advisory, got %+v", r3.CalorieAdvisory)
	}

	// Streak calculation: 3 consecutive days of meal logs ending today.
	r4 := eval.Evaluate(AdherenceInput{
		NowLocal:       now,
		Location:       time.UTC,
		CaloriesTarget: 2000,
		MealLogs: []entity.MealLog{
			{Calories: 1800, LoggedAt: now},
			{Calories: 1900, LoggedAt: now.AddDate(0, 0, -1)},
			{Calories: 1950, LoggedAt: now.AddDate(0, 0, -2)},
		},
	})
	if r4.StreakDays != 3 {
		t.Fatalf("expected StreakDays=3, got %d", r4.StreakDays)
	}
}
