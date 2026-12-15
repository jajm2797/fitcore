package handler

import (
	"context"
	"encoding/json"
	"net/http"
	"time"

	"github.com/google/uuid"

	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type healthMetricsSyncer interface {
	Execute(ctx context.Context, in apphealth.SyncHealthMetricsInput) ([]entity.HealthDailyMetric, error)
}

type dailyHealthMetricGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, metricDate string) (*entity.HealthDailyMetric, error)
}

// HealthMetricsHandler exposes wearable Health Connect synchronization endpoints.
type HealthMetricsHandler struct {
	syncMetrics healthMetricsSyncer
	getDaily    dailyHealthMetricGetter
}

// NewHealthMetricsHandler constructs a HealthMetricsHandler.
func NewHealthMetricsHandler(
	syncMetrics healthMetricsSyncer,
	getDaily dailyHealthMetricGetter,
) *HealthMetricsHandler {
	return &HealthMetricsHandler{
		syncMetrics: syncMetrics,
		getDaily:    getDaily,
	}
}

type healthDailyMetricItemDTO struct {
	MetricDate     string  `json:"metric_date"`
	Steps          int     `json:"steps"`
	ActiveCalories float64 `json:"active_calories"`
	AvgHeartRate   *int    `json:"avg_heart_rate"`
	SleepMinutes   *int    `json:"sleep_minutes"`
	SourceApp      string  `json:"source_app"`
}

type upsertHealthDailyRequest struct {
	Metrics []healthDailyMetricItemDTO `json:"metrics"`
	// Single-day shorthand fields supported when Metrics is omitted.
	MetricDate     string  `json:"metric_date"`
	Steps          int     `json:"steps"`
	ActiveCalories float64 `json:"active_calories"`
	AvgHeartRate   *int    `json:"avg_heart_rate"`
	SleepMinutes   *int    `json:"sleep_minutes"`
	SourceApp      string  `json:"source_app"`
}

type healthDailyMetricResponseDTO struct {
	ID             string    `json:"id"`
	MetricDate     string    `json:"metric_date"`
	Steps          int       `json:"steps"`
	ActiveCalories float64   `json:"active_calories"`
	AvgHeartRate   *int      `json:"avg_heart_rate"`
	SleepMinutes   *int      `json:"sleep_minutes"`
	SourceApp      string    `json:"source_app"`
	SyncedAt       time.Time `json:"synced_at"`
}

type upsertHealthDailyResponseDTO struct {
	SyncedCount int                            `json:"synced_count"`
	Metrics     []healthDailyMetricResponseDTO `json:"metrics"`
}

func toHealthDailyMetricResponseDTO(m entity.HealthDailyMetric) healthDailyMetricResponseDTO {
	return healthDailyMetricResponseDTO{
		ID:             m.ID.String(),
		MetricDate:     m.MetricDate,
		Steps:          m.Steps,
		ActiveCalories: m.ActiveCalories,
		AvgHeartRate:   m.AvgHeartRate,
		SleepMinutes:   m.SleepMinutes,
		SourceApp:      m.SourceApp,
		SyncedAt:       m.SyncedAt,
	}
}

// UpsertDaily handles PUT /api/v1/health/daily (single-day or batch upsert).
func (h *HealthMetricsHandler) UpsertDaily(w http.ResponseWriter, r *http.Request) {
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

	var req upsertHealthDailyRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid JSON body")
		return
	}

	items := req.Metrics
	if len(items) == 0 && req.MetricDate != "" {
		items = []healthDailyMetricItemDTO{{
			MetricDate:     req.MetricDate,
			Steps:          req.Steps,
			ActiveCalories: req.ActiveCalories,
			AvgHeartRate:   req.AvgHeartRate,
			SleepMinutes:   req.SleepMinutes,
			SourceApp:      req.SourceApp,
		}}
	}

	domainItems := make([]entity.HealthDailyMetric, 0, len(items))
	for _, it := range items {
		domainItems = append(domainItems, entity.HealthDailyMetric{
			MetricDate:     it.MetricDate,
			Steps:          it.Steps,
			ActiveCalories: it.ActiveCalories,
			AvgHeartRate:   it.AvgHeartRate,
			SleepMinutes:   it.SleepMinutes,
			SourceApp:      it.SourceApp,
		})
	}

	synced, err := h.syncMetrics.Execute(r.Context(), apphealth.SyncHealthMetricsInput{
		UserID:   userID,
		Location: loc,
		Metrics:  domainItems,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]healthDailyMetricResponseDTO, 0, len(synced))
	for _, m := range synced {
		out = append(out, toHealthDailyMetricResponseDTO(m))
	}

	httpx.WriteJSON(w, http.StatusOK, upsertHealthDailyResponseDTO{
		SyncedCount: len(out),
		Metrics:     out,
	})
}

// GetDaily handles GET /api/v1/health/daily?date=YYYY-MM-DD&tz=IANA_TZ.
func (h *HealthMetricsHandler) GetDaily(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	localDate, _, err := parseLocalDateAndTZ(r)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	metric, err := h.getDaily.Execute(r.Context(), userID, localDate.Format("2006-01-02"))
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusOK, toHealthDailyMetricResponseDTO(*metric))
}
