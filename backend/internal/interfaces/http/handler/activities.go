package handler

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/activities"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type activityLogger interface {
	Execute(ctx context.Context, in activities.LogActivityInput) (*entity.ActivityLog, error)
}

type dailyActivitiesGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, localDate time.Time, loc *time.Location) (*entity.DailyActivitySummary, error)
}

type activityDeleter interface {
	Execute(ctx context.Context, userID, activityID uuid.UUID) error
}

// ActivitiesHandler exposes workout/activity logging, daily summary, and deletion endpoints.
type ActivitiesHandler struct {
	logActivity activityLogger
	getDaily    dailyActivitiesGetter
	deleteEntry activityDeleter
}

// NewActivitiesHandler constructs an ActivitiesHandler.
func NewActivitiesHandler(
	logActivity activityLogger,
	getDaily dailyActivitiesGetter,
	deleteEntry activityDeleter,
) *ActivitiesHandler {
	return &ActivitiesHandler{
		logActivity: logActivity,
		getDaily:    getDaily,
		deleteEntry: deleteEntry,
	}
}

type activityLogDTO struct {
	ID              string    `json:"id"`
	UserID          string    `json:"user_id"`
	ActivityType    string    `json:"activity_type"`
	Title           string    `json:"title"`
	DurationMinutes int       `json:"duration_minutes"`
	CaloriesBurned  float64   `json:"calories_burned"`
	Notes           *string   `json:"notes"`
	PerformedAt     time.Time `json:"performed_at"`
	CreatedAt       time.Time `json:"created_at"`
}

type dailyActivitySummaryDTO struct {
	Date                 string           `json:"date"`
	TotalCaloriesBurned  float64          `json:"total_calories_burned"`
	TotalDurationMinutes int              `json:"total_duration_minutes"`
	Activities           []activityLogDTO `json:"activities"`
}

func toActivityLogDTO(a *entity.ActivityLog) activityLogDTO {
	return activityLogDTO{
		ID:              a.ID.String(),
		UserID:          a.UserID.String(),
		ActivityType:    string(a.ActivityType),
		Title:           a.Title,
		DurationMinutes: a.DurationMinutes,
		CaloriesBurned:  a.CaloriesBurned,
		Notes:           a.Notes,
		PerformedAt:     a.PerformedAt,
		CreatedAt:       a.CreatedAt,
	}
}

// LogActivity handles POST /api/v1/activities.
func (h *ActivitiesHandler) LogActivity(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		ActivityType    string  `json:"activity_type"`
		Title           string  `json:"title"`
		DurationMinutes int     `json:"duration_minutes"`
		CaloriesBurned  float64 `json:"calories_burned"`
		Notes           *string `json:"notes"`
		PerformedAt     *string `json:"performed_at"`
	}
	if !decode(w, r, &req) {
		return
	}

	var performedAt *time.Time
	if req.PerformedAt != nil && strings.TrimSpace(*req.PerformedAt) != "" {
		parsed, err := time.Parse(time.RFC3339, strings.TrimSpace(*req.PerformedAt))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "performed_at must be RFC3339 timestamp")
			return
		}
		performedAt = &parsed
	}

	entry, err := h.logActivity.Execute(r.Context(), activities.LogActivityInput{
		UserID:          userID,
		ActivityType:    entity.ActivityType(strings.TrimSpace(req.ActivityType)),
		Title:           req.Title,
		DurationMinutes: req.DurationMinutes,
		CaloriesBurned:  req.CaloriesBurned,
		Notes:           req.Notes,
		PerformedAt:     performedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toActivityLogDTO(entry))
}

// GetDaily handles GET /api/v1/activities/daily?date=YYYY-MM-DD&tz=IANA_TZ.
func (h *ActivitiesHandler) GetDaily(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	localDate, loc, err := parseLocalDateAndTZ(r)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	summary, err := h.getDaily.Execute(r.Context(), userID, localDate, loc)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]activityLogDTO, 0, len(summary.Activities))
	for i := range summary.Activities {
		out = append(out, toActivityLogDTO(&summary.Activities[i]))
	}

	httpx.WriteJSON(w, http.StatusOK, dailyActivitySummaryDTO{
		Date:                 summary.Date,
		TotalCaloriesBurned:  summary.TotalCaloriesBurned,
		TotalDurationMinutes: summary.TotalDurationMinutes,
		Activities:           out,
	})
}

// DeleteActivity handles DELETE /api/v1/activities/{id}.
func (h *ActivitiesHandler) DeleteActivity(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	activityID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid activity id")
		return
	}

	if err := h.deleteEntry.Execute(r.Context(), userID, activityID); err != nil {
		writeDomainError(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
