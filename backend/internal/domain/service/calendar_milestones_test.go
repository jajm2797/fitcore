package service

import (
	"testing"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestClassifyCalendarDayThresholds(t *testing.T) {
	const target = 2000.0

	if got := ClassifyCalendarDay(0, target, 0); got != entity.CalendarDayEmpty {
		t.Fatalf("expected empty when mealCount=0, got %s", got)
	}
	if got := ClassifyCalendarDay(2100, target, 2); got != entity.CalendarDayOnTarget {
		t.Fatalf("expected on_target at target+100 (2100), got %s", got)
	}
	if got := ClassifyCalendarDay(2101, target, 2); got != entity.CalendarDaySlightlyOver {
		t.Fatalf("expected slightly_over at target+101 (2101), got %s", got)
	}
	if got := ClassifyCalendarDay(2199, target, 2); got != entity.CalendarDaySlightlyOver {
		t.Fatalf("expected slightly_over at target+199 (2199), got %s", got)
	}
	if got := ClassifyCalendarDay(2200, target, 2); got != entity.CalendarDayOverTarget {
		t.Fatalf("expected over_target at target+200 (2200), got %s", got)
	}
}

func TestComputeMilestonesStreaksAndBadges(t *testing.T) {
	loc := time.UTC
	now := time.Date(2026, 12, 17, 12, 0, 0, 0, loc) // Thursday

	// 4-day streak ending today (Dec 14, 15, 16, 17) + older 5-day streak (Dec 1..5).
	var meals []entity.MealLog
	for _, offset := range []int{0, -1, -2, -3} {
		meals = append(meals, entity.MealLog{Calories: 500, LoggedAt: now.AddDate(0, 0, offset)})
	}
	for d := 1; d <= 5; d++ {
		meals = append(meals, entity.MealLog{
			Calories: 500,
			LoggedAt: time.Date(2026, 12, d, 12, 0, 0, 0, loc),
		})
	}
	// Extra meal today to reach 10 total meals.
	meals = append(meals, entity.MealLog{Calories: 400, LoggedAt: now})

	finishedAt := now
	report := ComputeMilestones(MilestonesInput{
		NowLocal:          now,
		Location:          loc,
		HydrationTargetMl: 2000,
		MealLogs:          meals,
		HydrationLogs: []entity.HydrationLog{
			{AmountMl: 2100, LoggedAt: now},
		},
		WorkoutSessions: []entity.WorkoutSession{
			{StartedAt: now, FinishedAt: &finishedAt},
		},
	})

	if report.CurrentStreak != 4 {
		t.Fatalf("expected current_streak=4, got %d", report.CurrentStreak)
	}
	if report.LongestStreak != 5 {
		t.Fatalf("expected longest_streak=5, got %d", report.LongestStreak)
	}
	if len(report.WeekDays) != 7 {
		t.Fatalf("expected 7 week_days, got %d", len(report.WeekDays))
	}
	// Week starts Sunday Dec 13 (false), Mon Dec 14..Thu Dec 17 (true), Fri-Sat (false).
	wantWeek := []bool{false, true, true, true, true, false, false}
	for i, w := range wantWeek {
		if report.WeekDays[i] != w {
			t.Fatalf("week_days[%d] = %v, want %v (full: %+v)", i, report.WeekDays[i], w, report.WeekDays)
		}
	}

	unlocked := make(map[string]bool)
	for _, b := range report.Badges {
		unlocked[b.ID] = b.Unlocked
	}
	if !unlocked["streak_3"] || unlocked["streak_7"] {
		t.Fatalf("unexpected streak badge states: streak_3=%v streak_7=%v", unlocked["streak_3"], unlocked["streak_7"])
	}
	if !unlocked["hydration_1"] || !unlocked["meals_10"] || !unlocked["workouts_1"] {
		t.Fatalf("expected hydration_1, meals_10, workouts_1 unlocked: %+v", unlocked)
	}
}
