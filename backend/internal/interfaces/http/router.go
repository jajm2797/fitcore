// Package http ensambla el router HTTP.
package http

import (
	"net/http"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"

	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

// Handlers agrupa los handlers y dependencias del router.
type Handlers struct {
	Health *handler.HealthHandler
	Auth   *handler.AuthHandler
	Users  *handler.UserHandler
	Tokens middleware.AccessTokenParser
}

// NewRouter registra middlewares y rutas versionadas.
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
		})
	})
	return r
}
