package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	appnutrition "github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/ai"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type memMealRepo struct {
	items []entity.MealLog
}

func (m *memMealRepo) Create(_ context.Context, entry *entity.MealLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	m.items = append(m.items, *entry)
	return nil
}

func (m *memMealRepo) CreateBatch(ctx context.Context, entries []entity.MealLog) error {
	for i := range entries {
		if err := m.Create(ctx, &entries[i]); err != nil {
			return err
		}
	}
	return nil
}

func (m *memMealRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.MealLog, error) {
	var out []entity.MealLog
	for _, it := range m.items {
		if it.UserID == userID && !it.LoggedAt.Before(start) && it.LoggedAt.Before(end) {
			out = append(out, it)
		}
	}
	// Order newest first.
	for i, j := 0, len(out)-1; i < j; i, j = i+1, j-1 {
		out[i], out[j] = out[j], out[i]
	}
	return out, nil
}

func (m *memMealRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, it := range m.items {
		if it.ID == id && it.UserID == userID {
			m.items = append(m.items[:i], m.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrMealLogNotFound
}

type memHydrationRepo struct {
	items []entity.HydrationLog
}

func (m *memHydrationRepo) Create(_ context.Context, entry *entity.HydrationLog) error {
	id, _ := uuid.NewV7()
	entry.ID = id
	m.items = append(m.items, *entry)
	return nil
}

func (m *memHydrationRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.HydrationLog, error) {
	var out []entity.HydrationLog
	for _, it := range m.items {
		if it.UserID == userID && !it.LoggedAt.Before(start) && it.LoggedAt.Before(end) {
			out = append(out, it)
		}
	}
	return out, nil
}

type stubFoodEstimator struct {
	est *entity.MealEstimate
	err error
}

func (s *stubFoodEstimator) EstimateFromImage(_ context.Context, _ string, _ []byte, _ string) (*entity.MealEstimate, error) {
	return s.est, s.err
}

func newNutritionTestRouter(estimator service.FoodVisionEstimator) (http.Handler, *security.JWTProvider, *memMealRepo) {
	jwtProvider := security.NewJWTProvider("test-secret-key-at-least-32-bytes-long")
	meals := &memMealRepo{}
	hydration := &memHydrationRepo{}

	nutritionHandler := handler.NewNutritionHandler(
		appnutrition.NewLogMealUseCase(meals),
		appnutrition.NewDeleteMealUseCase(meals),
		appnutrition.NewEstimateMealPhotoUseCase(estimator),
		appnutrition.NewLogHydrationUseCase(hydration),
		appnutrition.NewGetDailyIntakeUseCase(meals, hydration, nil, nil),
	)

	r := fchttp.NewRouter(fchttp.Handlers{
		Health:    &handler.HealthHandler{},
		Auth:      &handler.AuthHandler{},
		Users:     &handler.UserHandler{},
		Nutrition: nutritionHandler,
		Tokens:    jwtProvider,
	})
	return r, jwtProvider, meals
}

func TestNutritionEndpoints_ValidationAggregationAndIDOR(t *testing.T) {
	router, jwtProvider, _ := newNutritionTestRouter(&stubFoodEstimator{})

	userA := uuid.New()
	userB := uuid.New()
	tokA, _, err := jwtProvider.NewAccessToken(userA)
	if err != nil {
		t.Fatalf("NewAccessToken A: %v", err)
	}
	tokB, _, err := jwtProvider.NewAccessToken(userB)
	if err != nil {
		t.Fatalf("NewAccessToken B: %v", err)
	}

	// 1. Validation error on invalid meal payload.
	badReq := httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/meals", strings.NewReader(`{
		"meal_type": "brunch",
		"name": "Tostadas",
		"calories": 300
	}`))
	badReq.Header.Set("Authorization", "Bearer "+tokA)
	badRec := httptest.NewRecorder()
	router.ServeHTTP(badRec, badReq)
	if badRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 on invalid meal_type, got %d: %s", badRec.Code, badRec.Body.String())
	}

	// 2. Log meal for User A.
	today := time.Now().UTC().Format("2006-01-02")
	loggedAt := time.Now().UTC().Format(time.RFC3339)
	createReq := httptest.NewRequest(http.MethodPost, "/api/v1/nutrition/meals", strings.NewReader(`{
		"meal_type": "lunch",
		"name": "Pechuga con arroz",
		"source": "manual",
		"calories": 550,
		"protein_g": 45,
		"carbs_g": 60,
		"fats_g": 12,
		"logged_at": "`+loggedAt+`"
	}`))
	createReq.Header.Set("Authorization", "Bearer "+tokA)
	createRec := httptest.NewRecorder()
	router.ServeHTTP(createRec, createReq)
	if createRec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", createRec.Code, createRec.Body.String())
	}

	var created struct {
		ID string `json:"id"`
	}
	if err := json.Unmarshal(createRec.Body.Bytes(), &created); err != nil {
		t.Fatalf("unmarshal created meal: %v", err)
	}

	// 3. Log hydration for User A.
	hydReq := httptest.NewRequest(http.MethodPost, "/api/v1/hydration/logs", strings.NewReader(`{"amount_ml": 500}`))
	hydReq.Header.Set("Authorization", "Bearer "+tokA)
	hydRec := httptest.NewRecorder()
	router.ServeHTTP(hydRec, hydReq)
	if hydRec.Code != http.StatusCreated {
		t.Fatalf("expected 201 on hydration, got %d: %s", hydRec.Code, hydRec.Body.String())
	}

	// 4. Daily aggregation for User A.
	dailyReq := httptest.NewRequest(http.MethodGet, "/api/v1/nutrition/daily?date="+today, nil)
	dailyReq.Header.Set("Authorization", "Bearer "+tokA)
	dailyRec := httptest.NewRecorder()
	router.ServeHTTP(dailyRec, dailyReq)
	if dailyRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on daily, got %d: %s", dailyRec.Code, dailyRec.Body.String())
	}
	var daily struct {
		TotalCalories    float64 `json:"total_calories"`
		HydrationTotalMl int     `json:"hydration_total_ml"`
		Meals            []any   `json:"meals"`
	}
	if err := json.Unmarshal(dailyRec.Body.Bytes(), &daily); err != nil {
		t.Fatalf("unmarshal daily: %v", err)
	}
	if daily.TotalCalories != 550 || daily.HydrationTotalMl != 500 || len(daily.Meals) != 1 {
		t.Fatalf("unexpected daily summary for User A: %+v", daily)
	}

	// 5. IDOR: User B cannot delete User A's meal (returns 404) and sees 0 meals in daily summary.
	delByB := httptest.NewRequest(http.MethodDelete, "/api/v1/nutrition/meals/"+created.ID, nil)
	delByB.Header.Set("Authorization", "Bearer "+tokB)
	delByBRec := httptest.NewRecorder()
	router.ServeHTTP(delByBRec, delByB)
	if delByBRec.Code != http.StatusNotFound {
		t.Fatalf("expected 404 on IDOR delete by User B, got %d", delByBRec.Code)
	}

	dailyByB := httptest.NewRequest(http.MethodGet, "/api/v1/nutrition/daily", nil)
	dailyByB.Header.Set("Authorization", "Bearer "+tokB)
	dailyByBRec := httptest.NewRecorder()
	router.ServeHTTP(dailyByBRec, dailyByB)
	var dailyB struct {
		TotalCalories float64 `json:"total_calories"`
		Meals         []any   `json:"meals"`
	}
	_ = json.Unmarshal(dailyByBRec.Body.Bytes(), &dailyB)
	if dailyB.TotalCalories != 0 || len(dailyB.Meals) != 0 {
		t.Fatalf("expected empty summary for User B, got %+v", dailyB)
	}

	// 6. User A deletes their own meal -> 204.
	delByA := httptest.NewRequest(http.MethodDelete, "/api/v1/nutrition/meals/"+created.ID, nil)
	delByA.Header.Set("Authorization", "Bearer "+tokA)
	delByARec := httptest.NewRecorder()
	router.ServeHTTP(delByARec, delByA)
	if delByARec.Code != http.StatusNoContent {
		t.Fatalf("expected 204 on delete by User A, got %d", delByARec.Code)
	}
}

func TestEstimatePhoto_MimeOversizeAnd503(t *testing.T) {
	// 1. Real GeminiFoodEstimator with empty API key -> 503.
	router503, jwtProvider, meals := newNutritionTestRouter(ai.NewGeminiFoodEstimator("", ""))
	tok, _, _ := jwtProvider.NewAccessToken(uuid.New())

	validJPEG := []byte{0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 'J', 'F', 'I', 'F', 0x00, 0x01}
	req503 := newMultipartImageRequest(t, "/api/v1/nutrition/estimate-photo", "meal.jpg", validJPEG, "Pollo")
	req503.Header.Set("Authorization", "Bearer "+tok)
	rec503 := httptest.NewRecorder()
	router503.ServeHTTP(rec503, req503)
	if rec503.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 when GEMINI_API_KEY is unset, got %d: %s", rec503.Code, rec503.Body.String())
	}

	// 2. Magic-byte MIME rejection (plain text disguised as .jpg -> 415).
	reqBadMime := newMultipartImageRequest(t, "/api/v1/nutrition/estimate-photo", "meal.jpg", []byte("not an image at all"), "")
	reqBadMime.Header.Set("Authorization", "Bearer "+tok)
	recBadMime := httptest.NewRecorder()
	router503.ServeHTTP(recBadMime, reqBadMime)
	if recBadMime.Code != http.StatusUnsupportedMediaType {
		t.Fatalf("expected 415 on invalid magic bytes, got %d: %s", recBadMime.Code, recBadMime.Body.String())
	}

	// 3. Oversized upload (> 5 MB -> 413).
	oversized := bytes.Repeat([]byte{0xFF}, (5<<20)+10)
	copy(oversized[:4], []byte{0xFF, 0xD8, 0xFF, 0xE0})
	reqBig := newMultipartImageRequest(t, "/api/v1/nutrition/estimate-photo", "big.jpg", oversized, "")
	reqBig.Header.Set("Authorization", "Bearer "+tok)
	recBig := httptest.NewRecorder()
	router503.ServeHTTP(recBig, reqBig)
	if recBig.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413 on oversized upload, got %d: %s", recBig.Code, recBig.Body.String())
	}

	// 4. Valid estimation returns MealEstimate without auto-saving.
	routerOK, jwtOK, mealsOK := newNutritionTestRouter(&stubFoodEstimator{
		est: &entity.MealEstimate{
			Name:       "Bowl de salmón",
			Calories:   610,
			ProteinG:   42,
			CarbsG:     55,
			FatsG:      22,
			Confidence: "high",
			Notes:      "Salmón, arroz y aguacate",
		},
	})
	tokOK, _, _ := jwtOK.NewAccessToken(uuid.New())
	reqOK := newMultipartImageRequest(t, "/api/v1/nutrition/estimate-photo", "bowl.jpg", validJPEG, "Almuerzo")
	reqOK.Header.Set("Authorization", "Bearer "+tokOK)
	recOK := httptest.NewRecorder()
	routerOK.ServeHTTP(recOK, reqOK)
	if recOK.Code != http.StatusOK {
		t.Fatalf("expected 200 on valid estimate, got %d: %s", recOK.Code, recOK.Body.String())
	}
	if len(meals.items) != 0 || len(mealsOK.items) != 0 {
		t.Fatalf("estimate-photo must NOT auto-save meals")
	}
}

func newMultipartImageRequest(t *testing.T, url, filename string, content []byte, hint string) *http.Request {
	t.Helper()
	var body bytes.Buffer
	writer := multipart.NewWriter(&body)
	part, err := writer.CreateFormFile("image", filename)
	if err != nil {
		t.Fatalf("CreateFormFile: %v", err)
	}
	if _, err := part.Write(content); err != nil {
		t.Fatalf("part.Write: %v", err)
	}
	if hint != "" {
		if err := writer.WriteField("hint", hint); err != nil {
			t.Fatalf("WriteField: %v", err)
		}
	}
	if err := writer.Close(); err != nil {
		t.Fatalf("writer.Close: %v", err)
	}
	req := httptest.NewRequest(http.MethodPost, url, &body)
	req.Header.Set("Content-Type", writer.FormDataContentType())
	return req
}
