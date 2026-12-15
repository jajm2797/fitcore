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

// AnalyticsHandler exposes progress analytics endpoints.
type AnalyticsHandler struct {
	getProgress progressAnalyticsGetter
}

// NewAnalyticsHandler constructs an AnalyticsHandler.
func NewAnalyticsHandler(getProgress progressAnalyticsGetter) *AnalyticsHandler {
	return &AnalyticsHandler{getProgress: getProgress}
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
