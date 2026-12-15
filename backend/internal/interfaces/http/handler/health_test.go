package handler_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	domainhealth "github.com/jajm2797/fitcore/backend/internal/domain/health"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type stubHealthChecker struct {
	err error
}

func (s stubHealthChecker) Ping(context.Context) error {
	return s.err
}

var _ domainhealth.Repository = stubHealthChecker{}

func TestHealthEndpoint_NoAuthAndNoInternalLeaks(t *testing.T) {
	t.Setenv("APP_ENV", "production")
	jwt := security.NewJWTProvider("test-secret-key-32-bytes-minimum!")

	t.Run("healthy returns 200 without auth", func(t *testing.T) {
		router := fchttp.NewRouter(fchttp.Handlers{
			Health: handler.NewHealthHandler(apphealth.NewCheckUseCase(stubHealthChecker{})),
			Tokens: jwt,
		})
		req := httptest.NewRequest(http.MethodGet, "/api/v1/health", nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var body map[string]any
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatalf("decode health response: %v", err)
		}
		if body["status"] != "ok" || body["database"] != "up" {
			t.Fatalf("unexpected health body: %v", body)
		}
	})

	t.Run("degraded returns 503 without leaking raw DB error or hostname", func(t *testing.T) {
		rawErr := errors.New("dial tcp ep-neon-pooler.us-east-2.aws.neon.tech:5432: connection refused (postgres 17.2)")
		router := fchttp.NewRouter(fchttp.Handlers{
			Health: handler.NewHealthHandler(apphealth.NewCheckUseCase(stubHealthChecker{err: rawErr})),
			Tokens: jwt,
		})
		req := httptest.NewRequest(http.MethodGet, "/api/v1/health", nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)

		if rec.Code != http.StatusServiceUnavailable {
			t.Fatalf("expected 503, got %d", rec.Code)
		}
		rawBody := rec.Body.String()
		for _, forbidden := range []string{"neon.tech", "5432", "connection refused", "17.2"} {
			if strings.Contains(rawBody, forbidden) {
				t.Fatalf("health response leaked %q: %s", forbidden, rawBody)
			}
		}
	})
}
