package handler

import (
	"context"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type progressAnalyticsGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, days int, loc *time.Location) (*entity.ProgressAnalytics, error)
}

type weeklyAdherenceGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, loc *time.Location) (*entity.WeeklyAdherenceReport, error)
}

// AnalyticsHandler exposes progress analytics and weekly adherence endpoints.
type AnalyticsHandler struct {
	getProgress        progressAnalyticsGetter
	getWeeklyAdherence weeklyAdherenceGetter
}

// NewAnalyticsHandler constructs an AnalyticsHandler.
func NewAnalyticsHandler(getProgress progressAnalyticsGetter) *AnalyticsHandler {
	return &AnalyticsHandler{getProgress: getProgress}
}

// WithWeeklyAdherence attaches the weekly adherence use case to AnalyticsHandler.
func (h *AnalyticsHandler) WithWeeklyAdherence(getWeeklyAdherence weeklyAdherenceGetter) *AnalyticsHandler {
	h.getWeeklyAdherence = getWeeklyAdherence
	return h
}

type weightTrendPointDTO struct {
	Date       string    `json:"date"`
	WeightKg   float64   `json:"weight_kg"`
	BMI        *float64  `json:"bmi"`
	RecordedAt time.Time `json:"recorded_at"`
}

type dailyCalorieAdherencePointDTO struct {
	Date             string  `json:"date"`
	CaloriesConsumed float64 `json:"calories_consumed"`
	CaloriesBurned   float64 `json:"calories_burned"`
	CaloriesTarget   float64 `json:"calories_target"`
}

type progressAnalyticsDTO struct {
	Days          int                             `json:"days"`
	Timezone      string                          `json:"timezone"`
	WeightTrend   []weightTrendPointDTO           `json:"weight_trend"`
	CalorieSeries []dailyCalorieAdherencePointDTO `json:"calorie_series"`
}

// GetProgress handles GET /api/v1/analytics/progress?days=30&tz=IANA_TZ.
func (h *AnalyticsHandler) GetProgress(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	loc, err := parseTimezoneParam(r)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	days := 30
	if rawDays := strings.TrimSpace(r.URL.Query().Get("days")); rawDays != "" {
		parsed, err := strconv.Atoi(rawDays)
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "days must be an integer")
			return
		}
		days = parsed
	}

	progress, err := h.getProgress.Execute(r.Context(), userID, days, loc)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	weightOut := make([]weightTrendPointDTO, 0, len(progress.WeightTrend))
	for _, pt := range progress.WeightTrend {
		weightOut = append(weightOut, weightTrendPointDTO{
			Date:       pt.Date,
			WeightKg:   pt.WeightKg,
			BMI:        pt.BMI,
			RecordedAt: pt.RecordedAt,
		})
	}

	calorieOut := make([]dailyCalorieAdherencePointDTO, 0, len(progress.CalorieSeries))
	for _, pt := range progress.CalorieSeries {
		calorieOut = append(calorieOut, dailyCalorieAdherencePointDTO{
			Date:             pt.Date,
			CaloriesConsumed: pt.CaloriesConsumed,
			CaloriesBurned:   pt.CaloriesBurned,
			CaloriesTarget:   pt.CaloriesTarget,
		})
	}

	httpx.WriteJSON(w, http.StatusOK, progressAnalyticsDTO{
		Days:          progress.Days,
		Timezone:      progress.Timezone,
		WeightTrend:   weightOut,
		CalorieSeries: calorieOut,
	})
}

type wearableWeeklySummaryDTO struct {
	DaysSynced        int     `json:"days_synced"`
	AvgSteps          int     `json:"avg_steps"`
	AvgActiveCalories float64 `json:"avg_active_calories"`
	AvgHeartRate      *int    `json:"avg_heart_rate"`
	AvgSleepMinutes   *int    `json:"avg_sleep_minutes"`
}

type plateauAlertDTO struct {
	Triggered           bool     `json:"triggered"`
	Status              string   `json:"status"`
	WeightDeltaKg       *float64 `json:"weight_delta_kg"`
	RecentAvgWeightKg   *float64 `json:"recent_avg_weight_kg"`
	PriorAvgWeightKg    *float64 `json:"prior_avg_weight_kg"`
	CalorieAdherencePct float64  `json:"calorie_adherence_pct"`
	MessageKey          string   `json:"message_key"`
}

type calorieAdvisoryDTO struct {
	ShouldReview       bool     `json:"should_review"`
	Reason             string   `json:"reason"`
	WeeklyRateKg       *float64 `json:"weekly_rate_kg,omitempty"`
	SuggestedDeltaKcal *int     `json:"suggested_delta_kcal,omitempty"`
	MessageKey         string   `json:"message_key"`
}

type weeklyAdherenceReportDTO struct {
	Timezone                  string                   `json:"timezone"`
	StartDate                 string                   `json:"start_date"`
	EndDate                   string                   `json:"end_date"`
	CalorieAdherencePct       float64                  `json:"calorie_adherence_pct"`
	HydrationAdherencePct     float64                  `json:"hydration_adherence_pct"`
	TrainingSessionsCompleted int                      `json:"training_sessions_completed"`
	TrainingSessionsPlanned   int                      `json:"training_sessions_planned"`
	TrainingAdherencePct      float64                  `json:"training_adherence_pct"`
	StreakDays                int                      `json:"streak_days"`
	WearableSummary           wearableWeeklySummaryDTO `json:"wearable_summary"`
	Plateau                   plateauAlertDTO          `json:"plateau"`
	CalorieAdvisory           *calorieAdvisoryDTO      `json:"calorie_advisory,omitempty"`
}

// GetWeeklyAdherence handles GET /api/v1/analytics/weekly-adherence?tz=IANA_TZ.
func (h *AnalyticsHandler) GetWeeklyAdherence(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	if h.getWeeklyAdherence == nil {
		httpx.WriteError(w, http.StatusNotImplemented, "not_implemented", "weekly adherence is not configured")
		return
	}

	loc, err := parseTimezoneParam(r)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	report, err := h.getWeeklyAdherence.Execute(r.Context(), userID, loc)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	var advisoryDTO *calorieAdvisoryDTO
	if report.CalorieAdvisory != nil {
		advisoryDTO = &calorieAdvisoryDTO{
			ShouldReview:       report.CalorieAdvisory.ShouldReview,
			Reason:             report.CalorieAdvisory.Reason,
			WeeklyRateKg:       report.CalorieAdvisory.WeeklyRateKg,
			SuggestedDeltaKcal: report.CalorieAdvisory.SuggestedDeltaKcal,
			MessageKey:         report.CalorieAdvisory.MessageKey,
		}
	}

	httpx.WriteJSON(w, http.StatusOK, weeklyAdherenceReportDTO{
		Timezone:                  report.Timezone,
		StartDate:                 report.StartDate,
		EndDate:                   report.EndDate,
		CalorieAdherencePct:       report.CalorieAdherencePct,
		HydrationAdherencePct:     report.HydrationAdherencePct,
		TrainingSessionsCompleted: report.TrainingSessionsCompleted,
		TrainingSessionsPlanned:   report.TrainingSessionsPlanned,
		TrainingAdherencePct:      report.TrainingAdherencePct,
		StreakDays:                report.StreakDays,
		WearableSummary: wearableWeeklySummaryDTO{
			DaysSynced:        report.WearableSummary.DaysSynced,
			AvgSteps:          report.WearableSummary.AvgSteps,
			AvgActiveCalories: report.WearableSummary.AvgActiveCalories,
			AvgHeartRate:      report.WearableSummary.AvgHeartRate,
			AvgSleepMinutes:   report.WearableSummary.AvgSleepMinutes,
		},
		Plateau: plateauAlertDTO{
			Triggered:           report.Plateau.Triggered,
			Status:              report.Plateau.Status,
			WeightDeltaKg:       report.Plateau.WeightDeltaKg,
			RecentAvgWeightKg:   report.Plateau.RecentAvgWeightKg,
			PriorAvgWeightKg:    report.Plateau.PriorAvgWeightKg,
			CalorieAdherencePct: report.Plateau.CalorieAdherencePct,
			MessageKey:          report.Plateau.MessageKey,
		},
		CalorieAdvisory: advisoryDTO,
	})
}
