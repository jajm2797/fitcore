package http_test

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"

	app "github.com/jajm2797/fitcore/backend/internal/application/health"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type fakeRepo struct{ err error }

func (f fakeRepo) Ping(context.Context) error { return f.err }

func call(t *testing.T, err error) (*httptest.ResponseRecorder, map[string]any) {
	t.Helper()
	h := fchttp.NewRouter(handler.NewHealthHandler(app.NewCheckUseCase(fakeRepo{err})))
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/v1/health", nil))
	var body map[string]any
	if e := json.Unmarshal(rec.Body.Bytes(), &body); e != nil {
		t.Fatal(e)
	}
	return rec, body
}

func TestHealthOK(t *testing.T) {
	rec, body := call(t, nil)
	if rec.Code != 200 || body["status"] != "ok" {
		t.Fatalf("got %d %v", rec.Code, body)
	}
}

func TestHealthDegraded(t *testing.T) {
	rec, body := call(t, errors.New("down"))
	if rec.Code != 503 || body["database"] != "down" {
		t.Fatalf("got %d %v", rec.Code, body)
	}
}
