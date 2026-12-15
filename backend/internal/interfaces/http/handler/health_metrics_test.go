package handler_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"

	appanalytics "github.com/jajm2797/fitcore/backend/internal/application/analytics"
	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type fakeHealthMetricsRepo struct {
	mu   sync.Mutex
	rows map[string]entity.HealthDailyMetric
}

func newFakeHealthMetricsRepo() *fakeHealthMetricsRepo {
	return &fakeHealthMetricsRepo{rows: make(map[string]entity.HealthDailyMetric)}
}

func (r *fakeHealthMetricsRepo) key(userID uuid.UUID, date string) string {
	return userID.String() + "|" + date
}

func (r *fakeHealthMetricsRepo) UpsertBatch(_ context.Context, metrics []entity.HealthDailyMetric) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	for i := range metrics {
		k := r.key(metrics[i].UserID, metrics[i].MetricDate)
		if existing, ok := r.rows[k]; ok {
			metrics[i].ID = existing.ID
		} else {
			id, _ := uuid.NewV7()
			metrics[i].ID = id
		}
		if metrics[i].SyncedAt.IsZero() {
			metrics[i].SyncedAt = time.Now().UTC()
		}
		r.rows[k] = metrics[i]
	}
	return nil
}

func (r *fakeHealthMetricsRepo) FindByUserAndDate(_ context.Context, userID uuid.UUID, metricDate string) (*entity.HealthDailyMetric, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	m, ok := r.rows[r.key(userID, metricDate)]
	if !ok {
		return nil, domain.ErrHealthMetricNotFound
	}
	cp := m
	return &cp, nil
}

func (r *fakeHealthMetricsRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, startDate, endDate string) ([]entity.HealthDailyMetric, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	var out []entity.HealthDailyMetric
	for _, m := range r.rows {
		if m.UserID == userID && m.MetricDate >= startDate && m.MetricDate <= endDate {
			out = append(out, m)
		}
	}
	return out, nil
}

type fakeWeeklyAdherenceGetter struct {
	report *entity.WeeklyAdherenceReport
}

func (f *fakeWeeklyAdherenceGetter) Execute(_ context.Context, _ uuid.UUID, loc *time.Location) (*entity.WeeklyAdherenceReport, error) {
	cp := *f.report
	if loc != nil {
		cp.Timezone = loc.String()
	}
	return &cp, nil
}

func TestHealthMetricsAndWeeklyAdherenceEndpoints(t *testing.T) {
	jwt := security.NewJWTProvider("test-secret-key-32-bytes-minimum!")
	userA, _ := uuid.NewV7()
	userB, _ := uuid.NewV7()
	tokenA, _, err := jwt.NewAccessToken(userA)
	if err != nil {
		t.Fatalf("issue token A: %v", err)
	}
	tokenB, _, err := jwt.NewAccessToken(userB)
	if err != nil {
		t.Fatalf("issue token B: %v", err)
	}

	repo := newFakeHealthMetricsRepo()
	hmHandler := handler.NewHealthMetricsHandler(
		apphealth.NewSyncHealthMetricsUseCase(repo),
		apphealth.NewGetDailyHealthMetricUseCase(repo),
	)

	delta := -0.05
	analyticsHandler := handler.NewAnalyticsHandler(nil).WithWeeklyAdherence(&fakeWeeklyAdherenceGetter{
		report: &entity.WeeklyAdherenceReport{
			Timezone:                  "UTC",
			StartDate:                 "2026-12-08",
			EndDate:                   "2026-12-14",
			CalorieAdherencePct:       88.5,
			HydrationAdherencePct:     92.0,
			TrainingSessionsCompleted: 3,
			TrainingSessionsPlanned:   4,
			TrainingAdherencePct:      75.0,
			WearableSummary: entity.WearableWeeklySummary{
				DaysSynced:        5,
				AvgSteps:          9100,
				AvgActiveCalories: 420.5,
			},
			Plateau: entity.PlateauAlert{
				Triggered:           true,
				Status:              "plateau",
				WeightDeltaKg:       &delta,
				CalorieAdherencePct: 88.5,
				MessageKey:          "plateau_detected",
			},
		},
	})

	router := fchttp.NewRouter(fchttp.Handlers{
		HealthMetrics: hmHandler,
		Analytics:     analyticsHandler,
		Tokens:        jwt,
	})

	today := time.Now().UTC().Format("2006-01-02")

	// 1. PUT /api/v1/health/daily as User A
	body := `{"metric_date":"` + today + `","steps":8400,"active_calories":390.5,"avg_heart_rate":71,"sleep_minutes":430}`
	req := httptest.NewRequest(http.MethodPut, "/api/v1/health/daily?tz=America/Caracas", bytes.NewBufferString(body))
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("PUT health/daily expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// 2. GET /api/v1/health/daily as User A -> 200
	req = httptest.NewRequest(http.MethodGet, "/api/v1/health/daily?date="+today, nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET health/daily expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// 3. GET /api/v1/health/daily as User B -> 404 (isolation)
	req = httptest.NewRequest(http.MethodGet, "/api/v1/health/daily?date="+today, nil)
	req.Header.Set("Authorization", "Bearer "+tokenB)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("GET health/daily as User B expected 404, got %d", rec.Code)
	}

	// 4. Reject future date beyond tomorrow -> 400
	farFuture := time.Now().UTC().AddDate(0, 0, 5).Format("2006-01-02")
	req = httptest.NewRequest(http.MethodPut, "/api/v1/health/daily?tz=UTC", bytes.NewBufferString(`{"metric_date":"`+farFuture+`","steps":1000}`))
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("future date expected 400, got %d: %s", rec.Code, rec.Body.String())
	}

	// 5. Reject "Local" and invalid timezone on weekly-adherence -> 400
	for _, tz := range []string{"Local", "Mars/Olympus"} {
		req = httptest.NewRequest(http.MethodGet, "/api/v1/analytics/weekly-adherence?tz="+tz, nil)
		req.Header.Set("Authorization", "Bearer "+tokenA)
		rec = httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("tz=%q expected 400, got %d", tz, rec.Code)
		}
	}

	// 6. Valid weekly-adherence -> 200 with plateau triggered
	req = httptest.NewRequest(http.MethodGet, "/api/v1/analytics/weekly-adherence?tz=America/Caracas", nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("weekly-adherence expected 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var resp struct {
		Timezone string `json:"timezone"`
		Plateau  struct {
			Triggered bool   `json:"triggered"`
			Status    string `json:"status"`
		} `json:"plateau"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("unmarshal weekly adherence: %v", err)
	}
	if resp.Timezone != "America/Caracas" || !resp.Plateau.Triggered || resp.Plateau.Status != "plateau" {
		t.Fatalf("unexpected weekly adherence response: %+v", resp)
	}

	// 7. Reject oversized (> 1 MB) payload on PUT /api/v1/health/daily -> 400
	oversizedPad := make([]byte, (1<<20)+1024)
	for i := range oversizedPad {
		oversizedPad[i] = 'a'
	}
	oversizedBody := `{"metric_date":"` + today + `","source_app":"` + string(oversizedPad) + `"}`
	req = httptest.NewRequest(http.MethodPut, "/api/v1/health/daily?tz=UTC", bytes.NewBufferString(oversizedBody))
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("oversized body expected 400, got %d: %s", rec.Code, rec.Body.String())
	}

	// Ensure unused imports stay referenced via compile check.
	_ = appanalytics.NewGetWeeklyAdherenceUseCase
	_ = service.NewAdherenceEvaluator
}
