// Package http ensambla el router HTTP.
package http

import (
	"net/http"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"

	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

// NewRouter registra middlewares y rutas versionadas.
func NewRouter(health *handler.HealthHandler) http.Handler {
	r := chi.NewRouter()
	r.Use(chimw.RequestID, chimw.RealIP, chimw.Recoverer)

	r.Route("/api/v1", func(r chi.Router) {
		r.Get("/health", health.Get)
	})
	return r
}
