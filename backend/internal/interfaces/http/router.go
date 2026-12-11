// Package http wires the HTTP router and versioned API endpoints.
package http

import (
	"net/http"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"

	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

// Handlers groups the HTTP handlers and middleware dependencies mounted by the router.
type Handlers struct {
	Health     *handler.HealthHandler
	Auth       *handler.AuthHandler
	Users      *handler.UserHandler
	Biometrics *handler.BiometricsHandler
	Tokens     middleware.AccessTokenParser
}

// NewRouter registers global middlewares and versioned /api/v1 routes.
func NewRouter(h Handlers) http.Handler {
	r := chi.NewRouter()
	r.Use(chimw.RequestID, chimw.RealIP, chimw.Recoverer)

	r.Route("/api/v1", func(r chi.Router) {
		r.Get("/health", h.Health.Get)

		r.Post("/auth/google", h.Auth.Google)
		r.Post("/auth/refresh", h.Auth.Refresh)

		r.Group(func(r chi.Router) {
			r.Use(middleware.Auth(h.Tokens))
			r.Get("/users/me", h.Users.Me)

			if h.Biometrics != nil {
				r.Route("/biometrics", func(r chi.Router) {
					r.Put("/profile", h.Biometrics.UpsertProfile)
					r.Get("/summary", h.Biometrics.GetSummary)
					r.Post("/weights", h.Biometrics.LogWeight)
					r.Get("/weights", h.Biometrics.ListWeights)
				})
			}
		})
	})
	return r
}
