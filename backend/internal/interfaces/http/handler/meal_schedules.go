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

type mealSchedulesLister interface {
	Execute(ctx context.Context, userID uuid.UUID) ([]entity.MealSchedule, error)
}

type mealSchedulesUpserter interface {
	Execute(ctx context.Context, in nutrition.UpsertMealSchedulesInput) ([]entity.MealSchedule, error)
}

// MealSchedulesHandler exposes user meal schedule endpoints.
type MealSchedulesHandler struct {
	list   mealSchedulesLister
	upsert mealSchedulesUpserter
}

// NewMealSchedulesHandler constructs a MealSchedulesHandler.
func NewMealSchedulesHandler(list mealSchedulesLister, upsert mealSchedulesUpserter) *MealSchedulesHandler {
	return &MealSchedulesHandler{list: list, upsert: upsert}
}

type mealScheduleDTO struct {
	ID            string    `json:"id"`
	MealType      string    `json:"meal_type"`
	Label         string    `json:"label"`
	ScheduledTime string    `json:"scheduled_time"`
	Enabled       bool      `json:"enabled"`
	UpdatedAt     time.Time `json:"updated_at"`
}

func toMealScheduleDTO(s entity.MealSchedule) mealScheduleDTO {
	return mealScheduleDTO{
		ID:            s.ID.String(),
		MealType:      string(s.MealType),
		Label:         s.Label,
		ScheduledTime: s.ScheduledTime,
		Enabled:       s.Enabled,
		UpdatedAt:     s.UpdatedAt,
	}
}

// List handles GET /api/v1/nutrition/meal-schedules.
func (h *MealSchedulesHandler) List(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	schedules, err := h.list.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]mealScheduleDTO, 0, len(schedules))
	for _, s := range schedules {
		out = append(out, toMealScheduleDTO(s))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"schedules": out})
}

// Upsert handles PUT /api/v1/nutrition/meal-schedules.
func (h *MealSchedulesHandler) Upsert(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		Schedules []struct {
			MealType      string `json:"meal_type"`
			Label         string `json:"label"`
			ScheduledTime string `json:"scheduled_time"`
			Enabled       bool   `json:"enabled"`
		} `json:"schedules"`
	}
	if !decode(w, r, &req) {
		return
	}

	items := make([]nutrition.MealScheduleItemInput, 0, len(req.Schedules))
	for _, item := range req.Schedules {
		items = append(items, nutrition.MealScheduleItemInput{
			MealType:      entity.MealType(item.MealType),
			Label:         item.Label,
			ScheduledTime: item.ScheduledTime,
			Enabled:       item.Enabled,
		})
	}

	updated, err := h.upsert.Execute(r.Context(), nutrition.UpsertMealSchedulesInput{
		UserID:    userID,
		Schedules: items,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]mealScheduleDTO, 0, len(updated))
	for _, s := range updated {
		out = append(out, toMealScheduleDTO(s))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"schedules": out})
}
