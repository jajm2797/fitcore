package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	appnutrition "github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type memFoodRepo struct {
	items []entity.Food
}

func (m *memFoodRepo) Search(_ context.Context, userID uuid.UUID, query string, limit int) ([]entity.Food, error) {
	q := strings.ToLower(strings.TrimSpace(query))
	var out []entity.Food
	for _, it := range m.items {
		if it.UserID != nil && *it.UserID != userID {
			continue
		}
		if q != "" && !strings.Contains(strings.ToLower(it.Name), q) {
			continue
		}
		out = append(out, it)
		if len(out) >= limit {
			break
		}
	}
	return out, nil
}

func (m *memFoodRepo) Create(_ context.Context, food *entity.Food) error {
	id, _ := uuid.NewV7()
	food.ID = id
	food.CreatedAt = time.Now().UTC()
	m.items = append(m.items, *food)
	return nil
}

type memFavRepo struct {
	items []entity.FavoriteMeal
}

func (m *memFavRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.FavoriteMeal, error) {
	var out []entity.FavoriteMeal
	for _, it := range m.items {
		if it.UserID == userID {
			out = append(out, it)
		}
	}
	return out, nil
}

func (m *memFavRepo) Create(_ context.Context, fav *entity.FavoriteMeal) error {
	id, _ := uuid.NewV7()
	fav.ID = id
	fav.CreatedAt = time.Now().UTC()
	m.items = append(m.items, *fav)
	return nil
}

func (m *memFavRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, it := range m.items {
		if it.ID == id && it.UserID == userID {
			m.items = append(m.items[:i], m.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrFavoriteMealNotFound
}

type memReminderRepo struct {
	byUser map[uuid.UUID]entity.WaterReminder
}

func (m *memReminderRepo) FindByUserID(_ context.Context, userID uuid.UUID) (*entity.WaterReminder, error) {
	r, ok := m.byUser[userID]
	if !ok {
		return nil, domain.ErrWaterReminderNotFound
	}
	return &r, nil
}

func (m *memReminderRepo) Upsert(_ context.Context, reminder *entity.WaterReminder) error {
	if existing, ok := m.byUser[reminder.UserID]; ok {
		reminder.ID = existing.ID
	} else {
		id, _ := uuid.NewV7()
		reminder.ID = id
	}
	reminder.UpdatedAt = time.Now().UTC()
	m.byUser[reminder.UserID] = *reminder
	return nil
}

func newFoodsAndRemindersRouter(t *testing.T) (http.Handler, *security.JWTProvider) {
	t.Helper()
	jwt := security.NewJWTProvider("test-secret-key-32-bytes-minimum!")
	foodRepo := &memFoodRepo{
		items: []entity.Food{
			{
				ID:              uuid.MustParse("01930000-0000-7000-8000-000000000001"),
				UserID:          nil,
				Name:            "Arroz blanco cocido",
				CaloriesPer100g: 130,
				ProteinPer100g:  2.7,
				CarbsPer100g:    28.2,
				FatPer100g:      0.3,
				Source:          entity.FoodSourceCatalog,
			},
		},
	}
	favRepo := &memFavRepo{}
	reminderRepo := &memReminderRepo{byUser: map[uuid.UUID]entity.WaterReminder{}}

	r := fchttp.NewRouter(fchttp.Handlers{
		Health: handler.NewHealthHandler(nil),
		Auth:   handler.NewAuthHandler(nil, nil),
		Users:  handler.NewUserHandler(nil),
		Nutrition: handler.NewNutritionHandler(
			nil, nil, nil, nil, nil,
		),
		Foods: handler.NewFoodsHandler(
			appnutrition.NewSearchFoodsUseCase(foodRepo),
			appnutrition.NewCreateFoodUseCase(foodRepo),
			appnutrition.NewListFavoriteMealsUseCase(favRepo),
			appnutrition.NewCreateFavoriteMealUseCase(favRepo),
			appnutrition.NewDeleteFavoriteMealUseCase(favRepo),
		),
		WaterReminders: handler.NewWaterRemindersHandler(
			appnutrition.NewGetWaterReminderUseCase(reminderRepo),
			appnutrition.NewUpsertWaterReminderUseCase(reminderRepo),
		),
		Tokens: jwt,
	})
	return r, jwt
}

func TestFoodsAndFavoritesIsolation(t *testing.T) {
	router, jwt := newFoodsAndRemindersRouter(t)
	userA := uuid.New()
	userB := uuid.New()
	tokA, _, _ := jwt.NewAccessToken(userA)
	tokB, _, _ := jwt.NewAccessToken(userB)

	// User A creates a custom food.
	req := httptest.NewRequest(http.MethodPost, "/api/v1/foods", bytes.NewBufferString(`{
		"name":"Proteína whey A",
		"calories_per_100g":380,
		"protein_per_100g":78,
		"carbs_per_100g":8,
		"fat_per_100g":4
	}`))
	req.Header.Set("Authorization", "Bearer "+tokA)
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create food status=%d body=%s", rec.Code, rec.Body.String())
	}

	// User A sees both global and User A custom food.
	req = httptest.NewRequest(http.MethodGet, "/api/v1/foods?limit=25", nil)
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK || !strings.Contains(rec.Body.String(), "Proteína whey A") || !strings.Contains(rec.Body.String(), "Arroz blanco cocido") {
		t.Fatalf("user A search unexpected: status=%d body=%s", rec.Code, rec.Body.String())
	}

	// User B must NOT see User A's custom food.
	req = httptest.NewRequest(http.MethodGet, "/api/v1/foods?limit=25", nil)
	req.Header.Set("Authorization", "Bearer "+tokB)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK || strings.Contains(rec.Body.String(), "Proteína whey A") {
		t.Fatalf("user B leaked user A custom food: status=%d body=%s", rec.Code, rec.Body.String())
	}

	// User A creates a favorite meal.
	req = httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/favorites", bytes.NewBufferString(`{
		"meal_type":"breakfast",
		"name":"Arepa con queso",
		"calories":350,
		"protein_g":14,
		"carbs_g":46,
		"fats_g":12
	}`))
	req.Header.Set("Authorization", "Bearer "+tokA)
	req.Header.Set("Content-Type", "application/json")
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create favorite status=%d body=%s", rec.Code, rec.Body.String())
	}
	var favResp struct {
		ID string `json:"id"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &favResp)

	// User B cannot delete User A's favorite -> 404.
	req = httptest.NewRequest(http.MethodDelete, "/api/v1/nutrition/favorites/"+favResp.ID, nil)
	req.Header.Set("Authorization", "Bearer "+tokB)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("expected 404 deleting other user's favorite, got %d", rec.Code)
	}

	// User A deletes own favorite -> 204.
	req = httptest.NewRequest(http.MethodDelete, "/api/v1/nutrition/favorites/"+favResp.ID, nil)
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusNoContent {
		t.Fatalf("expected 204 deleting own favorite, got %d", rec.Code)
	}
}

func TestWaterRemindersEndpoints(t *testing.T) {
	router, jwt := newFoodsAndRemindersRouter(t)
	user := uuid.New()
	tok, _, _ := jwt.NewAccessToken(user)

	// GET before set -> returns default (08:00-21:00, 60 min, disabled).
	req := httptest.NewRequest(http.MethodGet, "/api/v1/hydration/reminders", nil)
	req.Header.Set("Authorization", "Bearer "+tok)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("get default reminder status=%d body=%s", rec.Code, rec.Body.String())
	}
	var got struct {
		StartMinute     int  `json:"start_minute"`
		EndMinute       int  `json:"end_minute"`
		IntervalMinutes int  `json:"interval_minutes"`
		IsEnabled       bool `json:"is_enabled"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &got)
	if got.StartMinute != 480 || got.EndMinute != 1260 || got.IntervalMinutes != 60 || got.IsEnabled {
		t.Fatalf("unexpected default reminder: %+v", got)
	}

	// PUT updates reminder settings.
	req = httptest.NewRequest(http.MethodPut, "/api/v1/hydration/reminders", bytes.NewBufferString(`{
		"start_minute":540,
		"end_minute":1200,
		"interval_minutes":45,
		"is_enabled":true
	}`))
	req.Header.Set("Authorization", "Bearer "+tok)
	req.Header.Set("Content-Type", "application/json")
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("put reminder status=%d body=%s", rec.Code, rec.Body.String())
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &got)
	if got.StartMinute != 540 || got.EndMinute != 1200 || got.IntervalMinutes != 45 || !got.IsEnabled {
		t.Fatalf("unexpected updated reminder: %+v", got)
	}

	// Invalid interval -> 400.
	req = httptest.NewRequest(http.MethodPut, "/api/v1/hydration/reminders", bytes.NewBufferString(`{
		"start_minute":540,
		"end_minute":1200,
		"interval_minutes":10,
		"is_enabled":true
	}`))
	req.Header.Set("Authorization", "Bearer "+tok)
	req.Header.Set("Content-Type", "application/json")
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid interval, got %d", rec.Code)
	}
}
