package service

import (
	"math"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

const (
	plateauWindowDays          = 7
	plateauMinHistoryDays      = 14
	plateauDeltaThresholdKg    = 0.2
	plateauMinCalorieAdherence = 75.0
)

// AdherenceInput holds pre-fetched domain data for pure 7-day adherence and plateau evaluation.
type AdherenceInput struct {
	NowLocal          time.Time
	Location          *time.Location
	CaloriesTarget    float64
	HydrationTargetMl int
	MealLogs          []entity.MealLog
	HydrationLogs     []entity.HydrationLog
	Routines          []entity.WeeklyRoutine
	WorkoutSessions   []entity.WorkoutSession
	SpinningSessions  []entity.SpinningSession
	ActivityLogs      []entity.ActivityLog
	WeightLogs        []entity.WeightLog
	HealthMetrics     []entity.HealthDailyMetric
}

// AdherenceEvaluator computes weekly adherence scores and plateau alerts using pure domain rules.
type AdherenceEvaluator struct{}

// NewAdherenceEvaluator constructs an AdherenceEvaluator.
func NewAdherenceEvaluator() *AdherenceEvaluator {
	return &AdherenceEvaluator{}
}

// Evaluate computes the 7-day adherence report and 14-day plateau status in the provided local timezone.
func (e *AdherenceEvaluator) Evaluate(in AdherenceInput) entity.WeeklyAdherenceReport {
	loc := in.Location
	if loc == nil {
		loc = time.UTC
	}
	nowLocal := in.NowLocal.In(loc)
	todayStart := time.Date(nowLocal.Year(), nowLocal.Month(), nowLocal.Day(), 0, 0, 0, 0, loc)
	start7 := todayStart.AddDate(0, 0, -(plateauWindowDays - 1))

	dayKeys := make([]string, plateauWindowDays)
	for i := 0; i < plateauWindowDays; i++ {
		dayKeys[i] = start7.AddDate(0, 0, i).Format("2006-01-02")
	}

	caloriesByDay := make(map[string]float64, plateauWindowDays)
	for _, m := range in.MealLogs {
		k := m.LoggedAt.In(loc).Format("2006-01-02")
		caloriesByDay[k] += m.Calories
	}

	hydrationByDay := make(map[string]int, plateauWindowDays)
	for _, h := range in.HydrationLogs {
		k := h.LoggedAt.In(loc).Format("2006-01-02")
		hydrationByDay[k] += h.AmountMl
	}

	calorieAdherence := computeCalorieAdherence(dayKeys, caloriesByDay, in.CaloriesTarget)
	hydrationAdherence := computeHydrationAdherence(dayKeys, hydrationByDay, in.HydrationTargetMl)

	plannedWeekdays := make(map[int]bool)
	for _, r := range in.Routines {
		if len(r.Exercises) > 0 || r.IncludeDailySpinning {
			plannedWeekdays[r.Weekday] = true
		}
	}
	plannedCount := len(plannedWeekdays)

	completedCount := 0
	for _, ws := range in.WorkoutSessions {
		if ws.FinishedAt != nil && !ws.StartedAt.In(loc).Before(start7) {
			completedCount++
		}
	}
	for _, sp := range in.SpinningSessions {
		if !sp.PerformedAt.In(loc).Before(start7) {
			completedCount++
		}
	}
	for _, act := range in.ActivityLogs {
		if !act.PerformedAt.In(loc).Before(start7) {
			completedCount++
		}
	}

	var trainingAdherence float64
	if plannedCount > 0 {
		trainingAdherence = math.Min(100, (float64(completedCount)/float64(plannedCount))*100)
	} else if completedCount > 0 {
		trainingAdherence = 100
	}

	wearableSummary := summarizeWearables(in.HealthMetrics)
	plateau := evaluatePlateau(todayStart, loc, in.WeightLogs, calorieAdherence)
	streakDays := computeStreakDays(dayKeys, caloriesByDay, hydrationByDay, in.ActivityLogs, in.WorkoutSessions, in.SpinningSessions, loc)
	advisory := evaluateCalorieAdvisory(plateau)

	return entity.WeeklyAdherenceReport{
		Timezone:                  loc.String(),
		StartDate:                 dayKeys[0],
		EndDate:                   dayKeys[len(dayKeys)-1],
		CalorieAdherencePct:       roundTo1(calorieAdherence),
		HydrationAdherencePct:     roundTo1(hydrationAdherence),
		TrainingSessionsCompleted: completedCount,
		TrainingSessionsPlanned:   plannedCount,
		TrainingAdherencePct:      roundTo1(trainingAdherence),
		StreakDays:                streakDays,
		WearableSummary:           wearableSummary,
		Plateau:                   plateau,
		CalorieAdvisory:           advisory,
	}
}

func computeCalorieAdherence(dayKeys []string, consumedByDay map[string]float64, target float64) float64 {
	if target <= 0 || len(dayKeys) == 0 {
		return 0
	}
	var sum float64
	for _, k := range dayKeys {
		consumed := consumedByDay[k]
		if consumed <= 0 {
			continue
		}
		ratioDiff := math.Abs(consumed-target) / target
		dayScore := math.Max(0, 1-ratioDiff) * 100
		if dayScore > 100 {
			dayScore = 100
		}
		sum += dayScore
	}
	return sum / float64(len(dayKeys))
}

func computeHydrationAdherence(dayKeys []string, mlByDay map[string]int, targetMl int) float64 {
	if targetMl <= 0 || len(dayKeys) == 0 {
		return 0
	}
	var sum float64
	for _, k := range dayKeys {
		ml := mlByDay[k]
		if ml <= 0 {
			continue
		}
		dayScore := math.Min(100, (float64(ml)/float64(targetMl))*100)
		sum += dayScore
	}
	return sum / float64(len(dayKeys))
}

func summarizeWearables(metrics []entity.HealthDailyMetric) entity.WearableWeeklySummary {
	n := len(metrics)
	if n == 0 {
		return entity.WearableWeeklySummary{}
	}
	var totalSteps int
	var totalCalories float64
	var hrSum, hrCount int
	var sleepSum, sleepCount int
	for _, m := range metrics {
		totalSteps += m.Steps
		totalCalories += m.ActiveCalories
		if m.AvgHeartRate != nil {
			hrSum += *m.AvgHeartRate
			hrCount++
		}
		if m.SleepMinutes != nil {
			sleepSum += *m.SleepMinutes
			sleepCount++
		}
	}
	summary := entity.WearableWeeklySummary{
		DaysSynced:        n,
		AvgSteps:          totalSteps / n,
		AvgActiveCalories: roundTo1(totalCalories / float64(n)),
	}
	if hrCount > 0 {
		avgHR := hrSum / hrCount
		summary.AvgHeartRate = &avgHR
	}
	if sleepCount > 0 {
		avgSleep := sleepSum / sleepCount
		summary.AvgSleepMinutes = &avgSleep
	}
	return summary
}

func evaluatePlateau(todayStart time.Time, loc *time.Location, logs []entity.WeightLog, calorieAdherence float64) entity.PlateauAlert {
	alert := entity.PlateauAlert{
		CalorieAdherencePct: roundTo1(calorieAdherence),
	}
	if len(logs) == 0 {
		alert.Status = "insufficient_data"
		alert.MessageKey = "insufficient_weight_history"
		return alert
	}

	recentStart := todayStart.AddDate(0, 0, -(plateauWindowDays - 1))
	priorStart := todayStart.AddDate(0, 0, -(plateauMinHistoryDays - 1))
	todayEnd := todayStart.AddDate(0, 0, 1)

	var earliest time.Time
	var recentSum, priorSum float64
	var recentCount, priorCount int

	for i, w := range logs {
		localT := w.RecordedAt.In(loc)
		if i == 0 || localT.Before(earliest) {
			earliest = localT
		}
		if !localT.Before(recentStart) && localT.Before(todayEnd) {
			recentSum += w.WeightKg
			recentCount++
		} else if !localT.Before(priorStart) && localT.Before(recentStart) {
			priorSum += w.WeightKg
			priorCount++
		}
	}

	earliestDay := time.Date(earliest.Year(), earliest.Month(), earliest.Day(), 0, 0, 0, 0, loc)
	has14DaysSpan := !earliestDay.After(priorStart)

	if !has14DaysSpan || recentCount == 0 || priorCount == 0 {
		alert.Status = "insufficient_data"
		alert.MessageKey = "insufficient_weight_history"
		return alert
	}

	recentAvg := roundTo2(recentSum / float64(recentCount))
	priorAvg := roundTo2(priorSum / float64(priorCount))
	delta := roundTo2(recentAvg - priorAvg)

	alert.RecentAvgWeightKg = &recentAvg
	alert.PriorAvgWeightKg = &priorAvg
	alert.WeightDeltaKg = &delta

	if delta >= -plateauDeltaThresholdKg && delta <= plateauDeltaThresholdKg && calorieAdherence >= plateauMinCalorieAdherence {
		alert.Triggered = true
		alert.Status = "plateau"
		alert.MessageKey = "plateau_detected"
		return alert
	}

	alert.Status = "on_track"
	alert.MessageKey = "on_track"
	return alert
}

func computeStreakDays(
	dayKeys []string,
	caloriesByDay map[string]float64,
	hydrationByDay map[string]int,
	activities []entity.ActivityLog,
	workouts []entity.WorkoutSession,
	spinning []entity.SpinningSession,
	loc *time.Location,
) int {
	if len(dayKeys) == 0 {
		return 0
	}
	activeDays := make(map[string]bool, len(dayKeys))
	for _, k := range dayKeys {
		if caloriesByDay[k] > 0 || hydrationByDay[k] > 0 {
			activeDays[k] = true
		}
	}
	for _, a := range activities {
		activeDays[a.PerformedAt.In(loc).Format("2006-01-02")] = true
	}
	for _, w := range workouts {
		if w.FinishedAt != nil {
			activeDays[w.StartedAt.In(loc).Format("2006-01-02")] = true
		}
	}
	for _, s := range spinning {
		activeDays[s.PerformedAt.In(loc).Format("2006-01-02")] = true
	}

	// Start from today; if today has no logs yet, allow streak from yesterday.
	idx := len(dayKeys) - 1
	if !activeDays[dayKeys[idx]] {
		idx--
	}
	streak := 0
	for idx >= 0 && activeDays[dayKeys[idx]] {
		streak++
		idx--
	}
	return streak
}

func evaluateCalorieAdvisory(plateau entity.PlateauAlert) *entity.CalorieAdvisory {
	if plateau.Status == "insufficient_data" || plateau.WeightDeltaKg == nil {
		return nil
	}
	delta := *plateau.WeightDeltaKg
	if plateau.Triggered {
		suggested := -150
		return &entity.CalorieAdvisory{
			ShouldReview:       true,
			Reason:             "plateau",
			WeeklyRateKg:       &delta,
			SuggestedDeltaKcal: &suggested,
			MessageKey:         "advisory_plateau",
		}
	}
	if delta < -1.0 {
		suggested := 200
		return &entity.CalorieAdvisory{
			ShouldReview:       true,
			Reason:             "excessive_loss",
			WeeklyRateKg:       &delta,
			SuggestedDeltaKcal: &suggested,
			MessageKey:         "advisory_excessive_loss",
		}
	}
	if delta > 0.75 {
		suggested := -150
		return &entity.CalorieAdvisory{
			ShouldReview:       true,
			Reason:             "excessive_gain",
			WeeklyRateKg:       &delta,
			SuggestedDeltaKcal: &suggested,
			MessageKey:         "advisory_excessive_gain",
		}
	}
	return nil
}

func roundTo1(v float64) float64 {
	return math.Round(v*10) / 10
}
