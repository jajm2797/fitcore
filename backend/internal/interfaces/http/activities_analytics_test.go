package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/google/uuid"

	appactivities "github.com/jajm2797/fitcore/backend/internal/application/activities"
	appanalytics "github.com/jajm2797/fitcore/backend/internal/application/analytics"
	appnutrition "github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type memActivityRepo struct {
	items []entity.ActivityLog
}

func (m *memActivityRepo) Create(_ context.Context, entry *entity.ActivityLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	m.items = append(m.items, *entry)
	return nil
}

func (m *memActivityRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.ActivityLog, error) {
	var out []entity.ActivityLog
	for _, it := range m.items {
		if it.UserID == userID && !it.PerformedAt.Before(start) && it.PerformedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

func (m *memActivityRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, it := range m.items {
		if it.ID == id && it.UserID == userID {
			m.items = append(m.items[:i], m.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrActivityLogNotFound
}

func newSprint4TestRouter() (http.Handler, *security.JWTProvider) {
	jwtProvider := security.NewJWTProvider("test-secret-key-at-least-32-bytes-long")
	meals := &memMealRepo{}
	hydration := &memHydrationRepo{}
	activities := &memActivityRepo{}
	bioRepo := &memBiometricsRepo{}
	weights := &memWeightsRepo{}
	calc := service.NewMetabolicCalculator()

	nutritionHandler := handler.NewNutritionHandler(
		appnutrition.NewLogMealUseCase(meals),
		appnutrition.NewDeleteMealUseCase(meals),
		appnutrition.NewEstimateMealPhotoUseCase(&stubFoodEstimator{}),
		appnutrition.NewLogHydrationUseCase(hydration),
		appnutrition.NewGetDailyIntakeUseCase(meals, hydration, weights, activities),
	)
	activitiesHandler := handler.NewActivitiesHandler(
		appactivities.NewLogActivityUseCase(activities),
		appactivities.NewGetDailyActivitiesUseCase(activities),
		appactivities.NewDeleteActivityUseCase(activities),
	)
	analyticsHandler := handler.NewAnalyticsHandler(
		appanalytics.NewGetProgressAnalyticsUseCase(bioRepo, weights, meals, activities, calc),
	)

	r := fchttp.NewRouter(fchttp.Handlers{
		Health:     &handler.HealthHandler{},
		Auth:       &handler.AuthHandler{},
		Users:      &handler.UserHandler{},
		Nutrition:  nutritionHandler,
		Activities: activitiesHandler,
		Analytics:  analyticsHandler,
		Tokens:     jwtProvider,
	})
	return r, jwtProvider
}

func TestActivitiesTimezoneAndAnalyticsEndpoints(t *testing.T) {
	router, jwtProvider := newSprint4TestRouter()
	userA := uuid.New()
	userB := uuid.New()

	tokenA, _, err := jwtProvider.NewAccessToken(userA)
	if err != nil {
		t.Fatal(err)
	}
	tokenB, _, err := jwtProvider.NewAccessToken(userB)
	if err != nil {
		t.Fatal(err)
	}

	// 1. Invalid timezone (including "Local"/"local") returns 400 on nutrition/daily, activities/daily, and analytics/progress.
	for _, path := range []string{
		"/api/v1/nutrition/daily?tz=Invalid/Zone",
		"/api/v1/activities/daily?tz=Invalid/Zone",
		"/api/v1/analytics/progress?days=30&tz=Invalid/Zone",
		"/api/v1/nutrition/daily?tz=Local",
		"/api/v1/activities/daily?tz=local",
		"/api/v1/analytics/progress?days=30&tz=Local",
	} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		req.Header.Set("Authorization", "Bearer "+tokenA)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("GET %s status = %d, want 400", path, rec.Code)
		}
	}

	// 2. Log activity at 2026-12-14T22:00:00-04:00 (2026-12-15T02:00:00Z)
	body := `{"activity_type":"hiit","title":"Tabata Sprint","duration_minutes":25,"calories_burned":290,"performed_at":"2026-12-14T22:00:00-04:00"}`
	req := httptest.NewRequest(http.MethodPost, "/api/v1/activities", bytes.NewBufferString(body))
	req.Header.Set("Authorization", "Bearer "+tokenA)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("POST /activities status = %d, body=%s", rec.Code, rec.Body.String())
	}
	var created struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &created); err != nil || created.ID == "" {
		t.Fatalf("decode created activity failed: %v", err)
	}

	// 3. Query nutrition/daily for 2026-12-14 in America/Caracas -> includes the activity and calories_burned.
	req = httptest.NewRequest(http.MethodGet, "/api/v1/nutrition/daily?date=2026-12-14&tz=America/Caracas", nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /nutrition/daily status = %d, body=%s", rec.Code, rec.Body.String())
	}
	var dailyNutrition struct {
		Date           string  `json:"date"`
		CaloriesBurned float64 `json:"calories_burned"`
		Activities     []any   `json:"activities"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &dailyNutrition); err != nil {
		t.Fatal(err)
	}
	if dailyNutrition.Date != "2026-12-14" || dailyNutrition.CaloriesBurned != 290 || len(dailyNutrition.Activities) != 1 {
		t.Fatalf("unexpected daily nutrition with tz: %+v", dailyNutrition)
	}

	// 4. Query activities/daily for 2026-12-14 in UTC -> 0 activities (since 22:00-04:00 is Dec 15 UTC).
	req = httptest.NewRequest(http.MethodGet, "/api/v1/activities/daily?date=2026-12-14&tz=UTC", nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /activities/daily status = %d", rec.Code)
	}
	var dailyAct struct {
		Activities []any `json:"activities"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &dailyAct); err != nil {
		t.Fatal(err)
	}
	if len(dailyAct.Activities) != 0 {
		t.Fatalf("expected 0 activities in UTC Dec 14, got %d", len(dailyAct.Activities))
	}

	// 5. Analytics progress validation & happy path.
	req = httptest.NewRequest(http.MethodGet, "/api/v1/analytics/progress?days=15&tz=America/Caracas", nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for days=15, got %d", rec.Code)
	}

	req = httptest.NewRequest(http.MethodGet, "/api/v1/analytics/progress?days=7&tz=America/Caracas", nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET /analytics/progress status = %d, body=%s", rec.Code, rec.Body.String())
	}

	// 6. Cross-user delete returns 404, owner delete returns 204.
	req = httptest.NewRequest(http.MethodDelete, "/api/v1/activities/"+created.ID, nil)
	req.Header.Set("Authorization", "Bearer "+tokenB)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("cross-user delete status = %d, want 404", rec.Code)
	}

	req = httptest.NewRequest(http.MethodDelete, "/api/v1/activities/"+created.ID, nil)
	req.Header.Set("Authorization", "Bearer "+tokenA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusNoContent {
		t.Fatalf("owner delete status = %d, want 204", rec.Code)
	}
}
