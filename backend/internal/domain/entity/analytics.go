package entity

import "time"

// WeightTrendPoint represents a single body weight and optional BMI measurement in a progress series.
type WeightTrendPoint struct {
	Date       string
	WeightKg   float64
	BMI        *float64
	RecordedAt time.Time
}

// DailyCalorieAdherencePoint represents daily consumed vs burned vs target calories for a local date.
type DailyCalorieAdherencePoint struct {
	Date             string
	CaloriesConsumed float64
	CaloriesBurned   float64
	CaloriesTarget   float64
}

// ProgressAnalytics aggregates weight/BMI trends and daily calorie adherence over a requested window.
type ProgressAnalytics struct {
	Days          int
	Timezone      string
	WeightTrend   []WeightTrendPoint
	CalorieSeries []DailyCalorieAdherencePoint
}

// PlateauAlert describes whether a weight plateau is detected based on 14-day weight history and calorie adherence.
type PlateauAlert struct {
	Triggered           bool
	Status              string
	WeightDeltaKg       *float64
	RecentAvgWeightKg   *float64
	PriorAvgWeightKg    *float64
	CalorieAdherencePct float64
	MessageKey          string
}

// WearableWeeklySummary aggregates synced Health Connect metrics over the 7-day window.
type WearableWeeklySummary struct {
	DaysSynced        int
	AvgSteps          int
	AvgActiveCalories float64
	AvgHeartRate      *int
	AvgSleepMinutes   *int
}

// CalorieAdvisory is a read-only suggestion to review calorie targets based on >=14 days of weight trend.
// It never mutates the user's stored biometric goal or calorie target.
type CalorieAdvisory struct {
	ShouldReview       bool
	Reason             string
	WeeklyRateKg       *float64
	SuggestedDeltaKcal *int
	MessageKey         string
}

// WeeklyAdherenceReport summarizes 7-day nutrition, hydration, training, wearable averages, and plateau status.
type WeeklyAdherenceReport struct {
	Timezone                  string
	StartDate                 string
	EndDate                   string
	CalorieAdherencePct       float64
	HydrationAdherencePct     float64
	TrainingSessionsCompleted int
	TrainingSessionsPlanned   int
	TrainingAdherencePct      float64
	StreakDays                int
	WearableSummary           WearableWeeklySummary
	Plateau                   PlateauAlert
	CalorieAdvisory           *CalorieAdvisory
}

// CalendarDayStatus classifies daily calorie adherence for calendar ring rendering.
type CalendarDayStatus string

const (
	CalendarDayOnTarget     CalendarDayStatus = "on_target"
	CalendarDaySlightlyOver CalendarDayStatus = "slightly_over"
	CalendarDayOverTarget   CalendarDayStatus = "over_target"
	CalendarDayEmpty        CalendarDayStatus = "empty"
)

// CalendarDaySummary represents a single day's adherence metrics and ring status.
type CalendarDaySummary struct {
	Date             string
	CaloriesConsumed float64
	CaloriesTarget   float64
	WaterMl          int
	MealCount        int
	Status           CalendarDayStatus
}

// CalendarRangeSummary holds adherence ring summaries across a requested date range.
type CalendarRangeSummary struct {
	StartDate string
	EndDate   string
	Days      []CalendarDaySummary
}

// MilestoneBadge represents a single achievable milestone derived from real user logs.
type MilestoneBadge struct {
	ID          string
	Title       string
	Description string
	Category    string
	Target      int
	Progress    int
	Unlocked    bool
}

// MilestonesReport summarizes streaks, current-week activity dots, and unlocked milestones.
type MilestonesReport struct {
	CurrentStreak int
	LongestStreak int
	UnlockedCount int
	TotalCount    int
	WeekDays      []bool
	Badges        []MilestoneBadge
}
