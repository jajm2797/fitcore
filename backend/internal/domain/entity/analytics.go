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
	WearableSummary           WearableWeeklySummary
	Plateau                   PlateauAlert
}
