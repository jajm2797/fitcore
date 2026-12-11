// Package middleware contiene middlewares HTTP propios.
package middleware

import (
	"context"
	"net/http"
	"strings"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
)

type ctxKey struct{}

// AccessTokenParser valida un access token y devuelve el user_id.
type AccessTokenParser interface {
	ParseAccessToken(token string) (uuid.UUID, error)
}

// Auth exige `Authorization: Bearer <token>` e inyecta el user_id en el contexto.
func Auth(parser AccessTokenParser) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			scheme, token, ok := strings.Cut(r.Header.Get("Authorization"), " ")
			if !ok || !strings.EqualFold(scheme, "Bearer") || strings.TrimSpace(token) == "" {
				httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "missing or malformed bearer token")
				return
			}
			id, err := parser.ParseAccessToken(strings.TrimSpace(token))
			if err != nil {
				httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "invalid or expired token")
				return
			}
			next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), ctxKey{}, id)))
		})
	}
}

// UserIDFromContext recupera el user_id inyectado por Auth.
func UserIDFromContext(ctx context.Context) (uuid.UUID, bool) {
	id, ok := ctx.Value(ctxKey{}).(uuid.UUID)
	return id, ok
}
