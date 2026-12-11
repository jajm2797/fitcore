package http_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/auth"
	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type fakePing struct{ err error }

func (f fakePing) Ping(context.Context) error { return f.err }

type fakeGoogle struct {
	s   *auth.Session
	err error
}

func (f fakeGoogle) Execute(context.Context, string) (*auth.Session, error) { return f.s, f.err }

type fakeMe struct {
	u   *entity.User
	err error
}

func (f fakeMe) Execute(context.Context, uuid.UUID) (*entity.User, error) { return f.u, f.err }

var jwtp = security.NewJWTProvider("test-secret")

func newRouter(pingErr error, g fakeGoogle, me fakeMe) http.Handler {
	return fchttp.NewRouter(fchttp.Handlers{
		Health: handler.NewHealthHandler(apphealth.NewCheckUseCase(fakePing{pingErr})),
		Auth:   handler.NewAuthHandler(g, g),
		Users:  handler.NewUserHandler(me),
		Tokens: jwtp,
	})
}

func do(h http.Handler, method, path, body, bearer string) (*httptest.ResponseRecorder, map[string]any) {
	req := httptest.NewRequest(method, path, strings.NewReader(body))
	if bearer != "" {
		req.Header.Set("Authorization", "Bearer "+bearer)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	var out map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	return rec, out
}

func TestHealth(t *testing.T) {
	rec, body := do(newRouter(nil, fakeGoogle{}, fakeMe{}), "GET", "/api/v1/health", "", "")
	if rec.Code != 200 || body["status"] != "ok" {
		t.Fatalf("got %d %v", rec.Code, body)
	}
	rec, body = do(newRouter(errors.New("down"), fakeGoogle{}, fakeMe{}), "GET", "/api/v1/health", "", "")
	if rec.Code != 503 || body["database"] != "down" {
		t.Fatalf("got %d %v", rec.Code, body)
	}
}

func sampleSession() *auth.Session {
	id, _ := uuid.NewV7()
	return &auth.Session{
		AccessToken: "a", RefreshToken: "r", AccessExpiresAt: time.Now(), RefreshExpiresAt: time.Now(),
		User: &entity.User{ID: id, Email: "ana@example.com", FullName: "Ana", AuthProvider: entity.AuthProviderGoogle},
	}
}

func TestAuthGoogle(t *testing.T) {
	ok := newRouter(nil, fakeGoogle{s: sampleSession()}, fakeMe{})
	rec, body := do(ok, "POST", "/api/v1/auth/google", `{"id_token":"x"}`, "")
	if rec.Code != 200 || body["access_token"] != "a" || body["user"].(map[string]any)["email"] != "ana@example.com" {
		t.Fatalf("got %d %v", rec.Code, body)
	}

	if rec, _ := do(ok, "POST", "/api/v1/auth/google", `{}`, ""); rec.Code != 400 {
		t.Fatalf("missing id_token: %d", rec.Code)
	}
	if rec, _ := do(ok, "POST", "/api/v1/auth/google", `not json`, ""); rec.Code != 400 {
		t.Fatalf("bad json: %d", rec.Code)
	}

	bad := newRouter(nil, fakeGoogle{err: domain.ErrInvalidGoogleToken}, fakeMe{})
	if rec, body := do(bad, "POST", "/api/v1/auth/google", `{"id_token":"x"}`, ""); rec.Code != 401 {
		t.Fatalf("invalid google token: %d %v", rec.Code, body)
	}
	boom := newRouter(nil, fakeGoogle{err: errors.New("db exploded")}, fakeMe{})
	if rec, body := do(boom, "POST", "/api/v1/auth/google", `{"id_token":"x"}`, ""); rec.Code != 500 || strings.Contains(rec.Body.String(), "exploded") {
		t.Fatalf("internal error leaked: %d %v", rec.Code, body)
	}
}

func TestAuthRefresh(t *testing.T) {
	ok := newRouter(nil, fakeGoogle{s: sampleSession()}, fakeMe{})
	if rec, _ := do(ok, "POST", "/api/v1/auth/refresh", `{"refresh_token":"r"}`, ""); rec.Code != 200 {
		t.Fatalf("got %d", rec.Code)
	}
	if rec, _ := do(ok, "POST", "/api/v1/auth/refresh", `{}`, ""); rec.Code != 400 {
		t.Fatalf("got %d", rec.Code)
	}
	bad := newRouter(nil, fakeGoogle{err: domain.ErrUnauthorized}, fakeMe{})
	if rec, _ := do(bad, "POST", "/api/v1/auth/refresh", `{"refresh_token":"r"}`, ""); rec.Code != 401 {
		t.Fatalf("got %d", rec.Code)
	}
}

func TestUsersMe(t *testing.T) {
	uid, _ := uuid.NewV7()
	h := newRouter(nil, fakeGoogle{}, fakeMe{u: &entity.User{ID: uid, Email: "ana@example.com", FullName: "Ana", AuthProvider: entity.AuthProviderGoogle}})

	if rec, _ := do(h, "GET", "/api/v1/users/me", "", ""); rec.Code != 401 {
		t.Fatalf("no token: %d", rec.Code)
	}
	if rec, _ := do(h, "GET", "/api/v1/users/me", "", "garbage"); rec.Code != 401 {
		t.Fatalf("garbage token: %d", rec.Code)
	}
	refresh, _, _ := jwtp.NewRefreshToken(uid)
	if rec, _ := do(h, "GET", "/api/v1/users/me", "", refresh); rec.Code != 401 {
		t.Fatalf("refresh token must not authorize: %d", rec.Code)
	}

	access, _, _ := jwtp.NewAccessToken(uid)
	rec, body := do(h, "GET", "/api/v1/users/me", "", access)
	if rec.Code != 200 || body["id"] != uid.String() {
		t.Fatalf("got %d %v", rec.Code, body)
	}

	gone := newRouter(nil, fakeGoogle{}, fakeMe{err: domain.ErrUserNotFound})
	if rec, _ := do(gone, "GET", "/api/v1/users/me", "", access); rec.Code != 404 {
		t.Fatalf("got %d", rec.Code)
	}
}
