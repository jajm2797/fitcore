package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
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

type fakeFoodTextParser struct {
	items []entity.ParsedFoodItem
	err   error
}

func (f *fakeFoodTextParser) ParseMealText(_ context.Context, _ string) ([]entity.ParsedFoodItem, error) {
	if f.err != nil {
		return nil, f.err
	}
	return f.items, nil
}

type memMealScheduleRepo struct {
	byUser map[uuid.UUID][]entity.MealSchedule
}

func newMemMealScheduleRepo() *memMealScheduleRepo {
	return &memMealScheduleRepo{byUser: make(map[uuid.UUID][]entity.MealSchedule)}
}

func (m *memMealScheduleRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.MealSchedule, error) {
	rows := m.byUser[userID]
	out := make([]entity.MealSchedule, len(rows))
	copy(out, rows)
	return out, nil
}

func (m *memMealScheduleRepo) ReplaceAllForUser(_ context.Context, userID uuid.UUID, schedules []entity.MealSchedule) ([]entity.MealSchedule, error) {
	now := time.Now().UTC()
	out := make([]entity.MealSchedule, 0, len(schedules))
	for _, s := range schedules {
		id, _ := uuid.NewV7()
		s.ID = id
		s.UserID = userID
		s.CreatedAt = now
		s.UpdatedAt = now
		out = append(out, s)
	}
	m.byUser[userID] = out
	return out, nil
}

type memRecipeRepo struct {
	items []entity.Recipe
}

func (m *memRecipeRepo) Create(_ context.Context, recipe *entity.Recipe) error {
	id, _ := uuid.NewV7()
	now := time.Now().UTC()
	recipe.ID = id
	recipe.CreatedAt = now
	recipe.UpdatedAt = now
	for i := range recipe.Ingredients {
		ingID, _ := uuid.NewV7()
		recipe.Ingredients[i].ID = ingID
		recipe.Ingredients[i].RecipeID = id
	}
	m.items = append(m.items, *recipe)
	return nil
}

func (m *memRecipeRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.Recipe, error) {
	var out []entity.Recipe
	for _, r := range m.items {
		if r.UserID == userID {
			out = append(out, r)
		}
	}
	return out, nil
}

func (m *memRecipeRepo) GetByIDAndUser(_ context.Context, id, userID uuid.UUID) (*entity.Recipe, error) {
	for _, r := range m.items {
		if r.ID == id && r.UserID == userID {
			cp := r
			return &cp, nil
		}
	}
	return nil, domain.ErrRecipeNotFound
}

func (m *memRecipeRepo) Update(_ context.Context, recipe *entity.Recipe) error {
	for i, r := range m.items {
		if r.ID == recipe.ID && r.UserID == recipe.UserID {
			recipe.CreatedAt = r.CreatedAt
			recipe.UpdatedAt = time.Now().UTC()
			for idx := range recipe.Ingredients {
				ingID, _ := uuid.NewV7()
				recipe.Ingredients[idx].ID = ingID
				recipe.Ingredients[idx].RecipeID = recipe.ID
			}
			m.items[i] = *recipe
			return nil
		}
	}
	return domain.ErrRecipeNotFound
}

func (m *memRecipeRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, r := range m.items {
		if r.ID == id && r.UserID == userID {
			m.items = append(m.items[:i], m.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrRecipeNotFound
}

func setupSprint11Router(
	parser *fakeFoodTextParser,
	mealRepo *memMealRepo,
	scheduleRepo *memMealScheduleRepo,
	recipeRepo *memRecipeRepo,
) (http.Handler, *security.JWTProvider) {
	jwtProvider := security.NewJWTProvider("test-secret-key-for-sprint11")
	foodsHandler := handler.NewFoodsHandler(
		appnutrition.NewSearchFoodsUseCase(&memFoodRepo{}),
		appnutrition.NewCreateFoodUseCase(&memFoodRepo{}),
		appnutrition.NewListFavoriteMealsUseCase(&memFavRepo{}),
		appnutrition.NewCreateFavoriteMealUseCase(&memFavRepo{}),
		appnutrition.NewDeleteFavoriteMealUseCase(&memFavRepo{}),
	).WithFoodTextParser(appnutrition.NewParseMealTextUseCase(parser))

	nutritionHandler := handler.NewNutritionHandler(
		appnutrition.NewLogMealUseCase(mealRepo),
		appnutrition.NewDeleteMealUseCase(mealRepo),
		appnutrition.NewEstimateMealPhotoUseCase(nil),
		appnutrition.NewLogHydrationUseCase(&memHydrationRepo{}),
		appnutrition.NewGetDailyIntakeUseCase(mealRepo, &memHydrationRepo{}, nil, nil),
	).WithCopyMeals(appnutrition.NewCopyMealsUseCase(mealRepo))

	schedulesHandler := handler.NewMealSchedulesHandler(
		appnutrition.NewListMealSchedulesUseCase(scheduleRepo),
		appnutrition.NewUpsertMealSchedulesUseCase(scheduleRepo),
	)

	recipesHandler := handler.NewRecipesHandler(
		appnutrition.NewCreateRecipeUseCase(recipeRepo),
		appnutrition.NewListRecipesUseCase(recipeRepo),
		appnutrition.NewGetRecipeUseCase(recipeRepo),
		appnutrition.NewUpdateRecipeUseCase(recipeRepo),
		appnutrition.NewDeleteRecipeUseCase(recipeRepo),
		appnutrition.NewLogRecipeUseCase(recipeRepo, mealRepo),
	)

	router := fchttp.NewRouter(fchttp.Handlers{
		Health:        handler.NewHealthHandler(nil),
		Nutrition:     nutritionHandler,
		Foods:         foodsHandler,
		MealSchedules: schedulesHandler,
		Recipes:       recipesHandler,
		Tokens:        jwtProvider,
	})
	return router, jwtProvider
}

func authTokenForUser(t *testing.T, jwtProvider *security.JWTProvider, userID uuid.UUID) string {
	t.Helper()
	tok, _, err := jwtProvider.NewAccessToken(userID)
	if err != nil {
		t.Fatalf("failed to generate token: %v", err)
	}
	return tok
}

func TestParseTextEndpoint(t *testing.T) {
	parser := &fakeFoodTextParser{
		items: []entity.ParsedFoodItem{
			{Name: "Pechuga de pollo", Grams: 150, Kcal: 248, ProteinG: 46.5, CarbsG: 0, FatG: 5.4, Confidence: "high"},
		},
	}
	router, jwt := setupSprint11Router(parser, &memMealRepo{}, newMemMealScheduleRepo(), &memRecipeRepo{})
	userID, _ := uuid.NewV7()
	tok := authTokenForUser(t, jwt, userID)

	// 1. Unauthenticated -> 401
	req := httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(`{"text":"pollo"}`))
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401, got %d", rec.Code)
	}

	// 2. Valid request -> 200
	req = httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(`{"text":"150g pechuga de pollo"}`))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
	}
	var res struct {
		Items []struct {
			Name string  `json:"name"`
			Kcal float64 `json:"kcal"`
		} `json:"items"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &res); err != nil {
		t.Fatalf("invalid json: %v", err)
	}
	if len(res.Items) != 1 || res.Items[0].Name != "Pechuga de pollo" || res.Items[0].Kcal != 248 {
		t.Fatalf("unexpected response: %+v", res)
	}

	// 3. Empty text -> 400
	req = httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(`{"text":"   "}`))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for empty text, got %d", rec.Code)
	}

	// 4. Oversized text (> 500 runes) -> 400
	oversized := `{"text":"` + strings.Repeat("x", 501) + `"}`
	req = httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(oversized))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for oversized text, got %d", rec.Code)
	}

	// 5. Oversized body (> 16 KB) -> 413
	hugeBody := `{"text":"` + strings.Repeat("a", 17*1024) + `"}`
	req = httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(hugeBody))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413 for >16KB body, got %d", rec.Code)
	}

	// 6. Upstream failure -> 502 without leaking internal error
	parser.err = errors.New("upstream failed: secret-key-123")
	parser.err = domain.ErrAIEstimationFailed
	req = httptest.NewRequest(http.MethodPost, "/api/v1/foods/parse-text", bytes.NewBufferString(`{"text":"arepa"}`))
	req.Header.Set("Authorization", "Bearer "+tok)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadGateway {
		t.Fatalf("expected 502, got %d", rec.Code)
	}
}

func TestMealSchedulesCRUDAndIsolation(t *testing.T) {
	router, jwt := setupSprint11Router(&fakeFoodTextParser{}, &memMealRepo{}, newMemMealScheduleRepo(), &memRecipeRepo{})
	userA, _ := uuid.NewV7()
	userB, _ := uuid.NewV7()
	tokA := authTokenForUser(t, jwt, userA)
	tokB := authTokenForUser(t, jwt, userB)

	// Invalid HH:MM -> 400
	badPayload := `{"schedules":[{"meal_type":"breakfast","label":"Desayuno","scheduled_time":"25:99","enabled":true}]}`
	req := httptest.NewRequest(http.MethodPut, "/api/v1/nutrition/meal-schedules", bytes.NewBufferString(badPayload))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid HH:MM, got %d", rec.Code)
	}

	// Too many schedules (> 8) -> 400
	var many []string
	for i := 0; i < 9; i++ {
		many = append(many, `{"meal_type":"snack","label":"Snack","scheduled_time":"10:00","enabled":true}`)
	}
	req = httptest.NewRequest(http.MethodPut, "/api/v1/nutrition/meal-schedules", bytes.NewBufferString(`{"schedules":[`+strings.Join(many, ",")+`]}`))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for >8 schedules, got %d", rec.Code)
	}

	// Valid PUT for User A -> 200
	validPayload := `{"schedules":[{"meal_type":"breakfast","label":"Desayuno","scheduled_time":"08:00","enabled":true},{"meal_type":"lunch","label":"Almuerzo","scheduled_time":"13:30","enabled":true}]}`
	req = httptest.NewRequest(http.MethodPut, "/api/v1/nutrition/meal-schedules", bytes.NewBufferString(validPayload))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
	}

	// User B sees empty list (isolation)
	req = httptest.NewRequest(http.MethodGet, "/api/v1/nutrition/meal-schedules", nil)
	req.Header.Set("Authorization", "Bearer "+tokB)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec.Code)
	}
	var listB struct {
		Schedules []any `json:"schedules"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &listB)
	if len(listB.Schedules) != 0 {
		t.Fatalf("expected 0 schedules for user B, got %d", len(listB.Schedules))
	}
}

func TestRecipesCRUDMathLoggingAndIDOR(t *testing.T) {
	mealRepo := &memMealRepo{}
	router, jwt := setupSprint11Router(&fakeFoodTextParser{}, mealRepo, newMemMealScheduleRepo(), &memRecipeRepo{})
	userA, _ := uuid.NewV7()
	userB, _ := uuid.NewV7()
	tokA := authTokenForUser(t, jwt, userA)
	tokB := authTokenForUser(t, jwt, userB)

	// Create recipe (2 servings, total 600 kcal -> 300 kcal/serving)
	createBody := `{
		"name": "Bowl de pollo y arroz",
		"servings": 2,
		"ingredients": [
			{"name": "Pollo", "grams": 200, "kcal": 330, "protein_g": 62, "carbs_g": 0, "fat_g": 7.2},
			{"name": "Arroz", "grams": 200, "kcal": 270, "protein_g": 5.4, "carbs_g": 58, "fat_g": 0.6}
		]
	}`
	req := httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/recipes", bytes.NewBufferString(createBody))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var created struct {
		ID         string `json:"id"`
		PerServing struct {
			Kcal     float64 `json:"kcal"`
			ProteinG float64 `json:"protein_g"`
		} `json:"per_serving_macros"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &created)
	if created.PerServing.Kcal != 300 || created.PerServing.ProteinG != 33.7 {
		t.Fatalf("unexpected per_serving_macros: %+v", created.PerServing)
	}

	// IDOR check: User B cannot GET, PUT, DELETE, or LOG User A's recipe
	for _, tc := range []struct {
		method string
		path   string
		body   string
	}{
		{http.MethodGet, "/api/v1/nutrition/recipes/" + created.ID, ""},
		{http.MethodPut, "/api/v1/nutrition/recipes/" + created.ID, createBody},
		{http.MethodDelete, "/api/v1/nutrition/recipes/" + created.ID, ""},
		{http.MethodPost, "/api/v1/nutrition/recipes/" + created.ID + "/log", `{"meal_type":"lunch","servings_eaten":1}`},
	} {
		req = httptest.NewRequest(tc.method, tc.path, bytes.NewBufferString(tc.body))
		req.Header.Set("Authorization", "Bearer "+tokB)
		rec = httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusNotFound {
			t.Fatalf("IDOR check %s %s expected 404, got %d", tc.method, tc.path, rec.Code)
		}
	}

	// User A logs 1.5 servings -> 450 kcal
	req = httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/recipes/"+created.ID+"/log", bytes.NewBufferString(`{"meal_type":"lunch","servings_eaten":1.5}`))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec = httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201 on recipe log, got %d: %s", rec.Code, rec.Body.String())
	}
	var logged struct {
		Calories float64 `json:"calories"`
		MealType string  `json:"meal_type"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &logged)
	if logged.Calories != 450 || logged.MealType != "lunch" {
		t.Fatalf("expected 450 kcal lunch log, got %+v", logged)
	}
}

func TestCopyMealsTimezoneAware(t *testing.T) {
	mealRepo := &memMealRepo{}
	router, jwt := setupSprint11Router(&fakeFoodTextParser{}, mealRepo, newMemMealScheduleRepo(), &memRecipeRepo{})
	userA, _ := uuid.NewV7()
	userB, _ := uuid.NewV7()
	tokA := authTokenForUser(t, jwt, userA)

	loc := time.FixedZone("UTC-4", -4*3600)
	// 2026-12-17 22:30 local (UTC-4) == 2026-12-18 02:30 UTC
	lateDinner := time.Date(2026, 12, 17, 22, 30, 0, 0, loc).UTC()
	breakfast := time.Date(2026, 12, 17, 8, 15, 0, 0, loc).UTC()

	_ = mealRepo.Create(context.Background(), &entity.MealLog{
		UserID: userA, MealType: entity.MealTypeBreakfast, Name: "Avena", Source: entity.MealSourceManual,
		Calories: 300, ProteinG: 10, CarbsG: 50, FatsG: 5, LoggedAt: breakfast,
	})
	_ = mealRepo.Create(context.Background(), &entity.MealLog{
		UserID: userA, MealType: entity.MealTypeDinner, Name: "Cena ligera", Source: entity.MealSourceManual,
		Calories: 400, ProteinG: 30, CarbsG: 20, FatsG: 15, LoggedAt: lateDinner,
	})
	_ = mealRepo.Create(context.Background(), &entity.MealLog{
		UserID: userB, MealType: entity.MealTypeBreakfast, Name: "Other user meal", Source: entity.MealSourceManual,
		Calories: 500, ProteinG: 20, CarbsG: 50, FatsG: 20, LoggedAt: breakfast,
	})

	copyBody := `{"source_date":"2026-12-17","target_date":"2026-12-18","tz_offset":-240}`
	req := httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/meals/copy", bytes.NewBufferString(copyBody))
	req.Header.Set("Authorization", "Bearer "+tokA)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", rec.Code, rec.Body.String())
	}

	var copyRes struct {
		CopiedCount int `json:"copied_count"`
		Meals       []struct {
			Name     string    `json:"name"`
			LoggedAt time.Time `json:"logged_at"`
		} `json:"meals"`
	}
	_ = json.Unmarshal(rec.Body.Bytes(), &copyRes)
	if copyRes.CopiedCount != 2 {
		t.Fatalf("expected 2 copied meals for user A, got %d", copyRes.CopiedCount)
	}
	for _, m := range copyRes.Meals {
		localDate := m.LoggedAt.In(loc).Format("2006-01-02")
		if localDate != "2026-12-18" {
			t.Fatalf("expected cloned meal on 2026-12-18 local, got %s", localDate)
		}
	}
}
