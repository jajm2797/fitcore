package service

import (
	"fmt"
	"sort"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

const MaxCalendarRangeDays = 62

// ClassifyCalendarDay classifies daily calorie adherence relative to target.
func ClassifyCalendarDay(caloriesConsumed, caloriesTarget float64, mealCount int) entity.CalendarDayStatus {
	if mealCount <= 0 {
		return entity.CalendarDayEmpty
	}
	if caloriesTarget <= 0 {
		return entity.CalendarDayOnTarget
	}
	if caloriesConsumed <= caloriesTarget+100 {
		return entity.CalendarDayOnTarget
	}
	if caloriesConsumed < caloriesTarget+200 {
		return entity.CalendarDaySlightlyOver
	}
	return entity.CalendarDayOverTarget
}

// BuildCalendarRange constructs daily adherence summaries for [startDay, endDay] inclusive in loc.
func BuildCalendarRange(
	startDay, endDay time.Time,
	loc *time.Location,
	caloriesTarget float64,
	meals []entity.MealLog,
	hydration []entity.HydrationLog,
) entity.CalendarRangeSummary {
	if loc == nil {
		loc = time.UTC
	}
	caloriesByDay := make(map[string]float64)
	mealCountByDay := make(map[string]int)
	for _, m := range meals {
		k := m.LoggedAt.In(loc).Format("2006-01-02")
		caloriesByDay[k] += m.Calories
		mealCountByDay[k]++
	}

	waterByDay := make(map[string]int)
	for _, h := range hydration {
		k := h.LoggedAt.In(loc).Format("2006-01-02")
		waterByDay[k] += h.AmountMl
	}

	var days []entity.CalendarDaySummary
	for d := startDay; !d.After(endDay); d = d.AddDate(0, 0, 1) {
		k := d.Format("2006-01-02")
		kcal := roundTo1(caloriesByDay[k])
		count := mealCountByDay[k]
		days = append(days, entity.CalendarDaySummary{
			Date:             k,
			CaloriesConsumed: kcal,
			CaloriesTarget:   caloriesTarget,
			WaterMl:          waterByDay[k],
			MealCount:        count,
			Status:           ClassifyCalendarDay(kcal, caloriesTarget, count),
		})
	}

	return entity.CalendarRangeSummary{
		StartDate: startDay.Format("2006-01-02"),
		EndDate:   endDay.Format("2006-01-02"),
		Days:      days,
	}
}

// MilestonesInput holds pre-fetched domain data for computing real streaks and milestones.
type MilestonesInput struct {
	NowLocal          time.Time
	Location          *time.Location
	HydrationTargetMl int
	MealLogs          []entity.MealLog
	HydrationLogs     []entity.HydrationLog
	WorkoutSessions   []entity.WorkoutSession
	SpinningSessions  []entity.SpinningSession
	ActivityLogs      []entity.ActivityLog
}

// ComputeMilestones derives streaks, current-week activity dots (Sun..Sat), and unlocked badges.
func ComputeMilestones(in MilestonesInput) entity.MilestonesReport {
	loc := in.Location
	if loc == nil {
		loc = time.UTC
	}
	nowLocal := in.NowLocal.In(loc)
	today := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)

	activeDays := make(map[string]bool)
	waterByDay := make(map[string]int)

	for _, m := range in.MealLogs {
		activeDays[m.LoggedAt.In(loc).Format("2006-01-02")] = true
	}
	for _, h := range in.HydrationLogs {
		k := h.LoggedAt.In(loc).Format("2006-01-02")
		waterByDay[k] += h.AmountMl
		if h.AmountMl > 0 {
			activeDays[k] = true
		}
	}
	completedWorkouts := 0
	for _, w := range in.WorkoutSessions {
		if w.FinishedAt != nil {
			activeDays[w.StartedAt.In(loc).Format("2006-01-02")] = true
			completedWorkouts++
		}
	}
	for _, s := range in.SpinningSessions {
		activeDays[s.PerformedAt.In(loc).Format("2006-01-02")] = true
		completedWorkouts++
	}
	for _, a := range in.ActivityLogs {
		activeDays[a.PerformedAt.In(loc).Format("2006-01-02")] = true
		completedWorkouts++
	}

	// Current streak: count backwards from today (or yesterday if today has no logs yet).
	cursor := today
	if !activeDays[cursor.Format("2006-01-02")] {
		cursor = cursor.AddDate(0, 0, -1)
	}
	currentStreak := 0
	for activeDays[cursor.Format("2006-01-02")] {
		currentStreak++
		cursor = cursor.AddDate(0, 0, -1)
	}

	// Longest streak across all active days.
	longestStreak := computeLongestStreak(activeDays)
	if currentStreak > longestStreak {
		longestStreak = currentStreak
	}

	// Current week (Sunday .. Saturday).
	offsetFromSunday := int(today.Weekday()) % 7 // time.Sunday == 0
	sunday := today.AddDate(0, 0, -offsetFromSunday)
	weekDays := make([]bool, 7)
	for i := 0; i < 7; i++ {
		weekDays[i] = activeDays[sunday.AddDate(0, 0, i).Format("2006-01-02")]
	}

	// Hydration goal days count.
	hydrationGoalDays := 0
	if in.HydrationTargetMl > 0 {
		for _, totalMl := range waterByDay {
			if totalMl >= in.HydrationTargetMl {
				hydrationGoalDays++
			}
		}
	}

	mealCount := len(in.MealLogs)
	badges := buildMilestonesCatalog(longestStreak, hydrationGoalDays, mealCount, completedWorkouts)
	unlockedCount := 0
	for _, b := range badges {
		if b.Unlocked {
			unlockedCount++
		}
	}

	return entity.MilestonesReport{
		CurrentStreak: currentStreak,
		LongestStreak: longestStreak,
		UnlockedCount: unlockedCount,
		TotalCount:    len(badges),
		WeekDays:      weekDays,
		Badges:        badges,
	}
}

func computeLongestStreak(activeDays map[string]bool) int {
	if len(activeDays) == 0 {
		return 0
	}
	dates := make([]time.Time, 0, len(activeDays))
	for k := range activeDays {
		if parsed, err := time.Parse("2006-01-02", k); err == nil {
			dates = append(dates, parsed)
		}
	}
	sort.Slice(dates, func(i, j int) bool { return dates[i].Before(dates[j]) })

	longest := 1
	run := 1
	for i := 1; i < len(dates); i++ {
		if dates[i].Sub(dates[i-1]) == 24*time.Hour {
			run++
			if run > longest {
				longest = run
			}
		} else if !dates[i].Equal(dates[i-1]) {
			run = 1
		}
	}
	return longest
}

func buildMilestonesCatalog(
	longestStreak int,
	hydrationGoalDays int,
	mealCount int,
	workoutCount int,
) []entity.MilestoneBadge {
	var badges []entity.MilestoneBadge

	streakTargets := []int{3, 7, 10, 30, 50, 100, 365}
	for _, target := range streakTargets {
		badges = append(badges, entity.MilestoneBadge{
			ID:          fmt.Sprintf("streak_%d", target),
			Title:       fmt.Sprintf("Racha de %d días", target),
			Description: fmt.Sprintf("Registra tu actividad o nutrición durante %d días seguidos.", target),
			Category:    "streak",
			Target:      target,
			Progress:    minInt(longestStreak, target),
			Unlocked:    longestStreak >= target,
		})
	}

	hydrationTargets := []struct {
		target int
		title  string
	}{
		{1, "Primera meta de agua"},
		{7, "7 días hidratado"},
		{30, "30 días hidratado"},
	}
	for _, h := range hydrationTargets {
		badges = append(badges, entity.MilestoneBadge{
			ID:          fmt.Sprintf("hydration_%d", h.target),
			Title:       h.title,
			Description: fmt.Sprintf("Alcanza tu meta diaria de hidratación en %d %s.", h.target, pluralDay(h.target)),
			Category:    "hydration",
			Target:      h.target,
			Progress:    minInt(hydrationGoalDays, h.target),
			Unlocked:    hydrationGoalDays >= h.target,
		})
	}

	mealTargets := []struct {
		target int
		title  string
	}{
		{1, "Primera comida"},
		{10, "10 comidas registradas"},
		{50, "50 comidas registradas"},
		{100, "Centenario nutricional"},
	}
	for _, m := range mealTargets {
		badges = append(badges, entity.MilestoneBadge{
			ID:          fmt.Sprintf("meals_%d", m.target),
			Title:       m.title,
			Description: fmt.Sprintf("Registra %d %s en tu diario.", m.target, pluralMeal(m.target)),
			Category:    "nutrition",
			Target:      m.target,
			Progress:    minInt(mealCount, m.target),
			Unlocked:    mealCount >= m.target,
		})
	}

	workoutTargets := []struct {
		target int
		title  string
	}{
		{1, "Primer entrenamiento"},
		{5, "5 entrenamientos"},
		{20, "20 entrenamientos"},
		{50, "50 entrenamientos"},
	}
	for _, w := range workoutTargets {
		badges = append(badges, entity.MilestoneBadge{
			ID:          fmt.Sprintf("workouts_%d", w.target),
			Title:       w.title,
			Description: fmt.Sprintf("Completa %d %s.", w.target, pluralWorkout(w.target)),
			Category:    "training",
			Target:      w.target,
			Progress:    minInt(workoutCount, w.target),
			Unlocked:    workoutCount >= w.target,
		})
	}

	return badges
}

func minInt(a, b int) int {
	if a < b {
		return a
	}
	return b
}

func pluralDay(n int) string {
	if n == 1 {
		return "día"
	}
	return "días"
}

func pluralMeal(n int) string {
	if n == 1 {
		return "comida"
	}
	return "comidas"
}

func pluralWorkout(n int) string {
	if n == 1 {
		return "entrenamiento"
	}
	return "entrenamientos"
}
