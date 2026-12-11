// Package handler contiene los handlers HTTP (adaptadores de entrada).
package handler

import (
	"encoding/json"
	"net/http"
	"time"

	app "github.com/jajm2797/fitcore/backend/internal/application/health"
)

// HealthHandler expone el caso de uso de salud.
type HealthHandler struct{ uc app.UseCase }

func NewHealthHandler(uc app.UseCase) *HealthHandler { return &HealthHandler{uc: uc} }

type healthResponse struct {
	Status    string    `json:"status"`
	Service   string    `json:"service"`
	Database  string    `json:"database"`
	CheckedAt time.Time `json:"checked_at"`
}

// Get responde 200 si todo está sano, 503 en caso contrario.
func (h *HealthHandler) Get(w http.ResponseWriter, r *http.Request) {
	st := h.uc.Check(r.Context())

	resp := healthResponse{Status: "ok", Service: st.Service, Database: "up", CheckedAt: st.CheckedAt}
	code := http.StatusOK
	if !st.Healthy() {
		resp.Status, resp.Database, code = "degraded", "down", http.StatusServiceUnavailable
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(resp)
}
