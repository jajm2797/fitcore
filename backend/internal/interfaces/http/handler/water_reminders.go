package handler

import (
	"context"
	"net/http"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type waterReminderGetter interface {
	Execute(ctx context.Context, userID uuid.UUID) (*entity.WaterReminder, error)
}

type waterReminderUpserter interface {
	Execute(ctx context.Context, in nutrition.UpsertWaterReminderInput) (*entity.WaterReminder, error)
}

// WaterRemindersHandler exposes hydration reminder preference endpoints.
type WaterRemindersHandler struct {
	getReminder    waterReminderGetter
	upsertReminder waterReminderUpserter
}

// NewWaterRemindersHandler constructs a WaterRemindersHandler.
func NewWaterRemindersHandler(
	getReminder waterReminderGetter,
	upsertReminder waterReminderUpserter,
) *WaterRemindersHandler {
	return &WaterRemindersHandler{
		getReminder:    getReminder,
		upsertReminder: upsertReminder,
	}
}

type waterReminderDTO struct {
	UserID          string    `json:"user_id"`
	StartMinute     int       `json:"start_minute"`
	EndMinute       int       `json:"end_minute"`
	IntervalMinutes int       `json:"interval_minutes"`
	IsEnabled       bool      `json:"is_enabled"`
	UpdatedAt       time.Time `json:"updated_at"`
}

func toWaterReminderDTO(w entity.WaterReminder) waterReminderDTO {
	return waterReminderDTO{
		UserID:          w.UserID.String(),
		StartMinute:     w.StartMinute,
		EndMinute:       w.EndMinute,
		IntervalMinutes: w.IntervalMinutes,
		IsEnabled:       w.IsEnabled,
		UpdatedAt:       w.UpdatedAt,
	}
}

// Get handles GET /api/v1/hydration/reminders.
func (h *WaterRemindersHandler) Get(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	reminder, err := h.getReminder.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusOK, toWaterReminderDTO(*reminder))
}

// Upsert handles PUT /api/v1/hydration/reminders.
func (h *WaterRemindersHandler) Upsert(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		StartMinute     int  `json:"start_minute"`
		EndMinute       int  `json:"end_minute"`
		IntervalMinutes int  `json:"interval_minutes"`
		IsEnabled       bool `json:"is_enabled"`
	}
	if !decode(w, r, &req) {
		return
	}

	updated, err := h.upsertReminder.Execute(r.Context(), nutrition.UpsertWaterReminderInput{
		UserID:          userID,
		StartMinute:     req.StartMinute,
		EndMinute:       req.EndMinute,
		IntervalMinutes: req.IntervalMinutes,
		IsEnabled:       req.IsEnabled,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusOK, toWaterReminderDTO(*updated))
}
