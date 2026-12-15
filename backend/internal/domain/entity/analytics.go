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
