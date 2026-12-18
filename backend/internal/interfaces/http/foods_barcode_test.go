package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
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
	infranutrition "github.com/jajm2797/fitcore/backend/internal/infrastructure/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

func TestFoodsBarcodeLookupHTTP(t *testing.T) {
	jwt := security.NewJWTProvider("test-secret-key-at-least-32-bytes-long")
	userID := uuid.Must(uuid.NewV7())
	token, _, err := jwt.NewAccessToken(userID)
	if err != nil {
		t.Fatalf("generate token: %v", err)
	}

	var receivedUserAgent string
	upstream := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		receivedUserAgent = r.Header.Get("User-Agent")
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/api/v2/product/7501055300075.json":
			_, _ = w.Write([]byte(`{
				"status": 1,
				"product": {
					"product_name": "Yogurt Griego Natural",
					"brands": "Oikos",
					"serving_size": "150 g",
					"nutriments": {
						"energy-kcal_100g": 59,
						"proteins_100g": 10.2,
						"carbohydrates_100g": 3.6,
						"fat_100g": 0.4
					}
				}
			}`))
		case "/api/v2/product/7591234567890.json":
			_, _ = w.Write([]byte(`{
				"status": 1,
				"product": {
					"product_name": "Harina de Maíz Local",
					"brands": "Marca Local",
					"nutriments": {}
				}
			}`))
		case "/api/v2/product/0000000000000.json":
			_, _ = w.Write([]byte(`{"status": 0}`))
		case "/api/v2/product/9999999999999.json":
			time.Sleep(150 * time.Millisecond)
			_, _ = w.Write([]byte(`{"status": 0}`))
		case "/api/v2/product/5000000000000.json":
			w.WriteHeader(http.StatusInternalServerError)
			_, _ = w.Write([]byte(`internal upstream stack trace`))
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer upstream.Close()

	client := infranutrition.NewOpenFoodFactsClient(
		infranutrition.WithOpenFoodFactsBaseURL(upstream.URL),
		infranutrition.WithOpenFoodFactsHTTPClient(&http.Client{Timeout: 60 * time.Millisecond}),
	)

	foodRepo := &memFoodRepo{}
	favRepo := &memFavRepo{}
	router := fchttp.NewRouter(fchttp.Handlers{
		Health: &handler.HealthHandler{},
		Foods: handler.NewFoodsHandler(
			appnutrition.NewSearchFoodsUseCase(foodRepo),
			appnutrition.NewCreateFoodUseCase(foodRepo),
			appnutrition.NewListFavoriteMealsUseCase(favRepo),
			appnutrition.NewCreateFavoriteMealUseCase(favRepo),
			appnutrition.NewDeleteFavoriteMealUseCase(favRepo),
		).WithBarcodeLookup(appnutrition.NewLookupFoodByBarcodeUseCase(client)),
		Tokens: jwt,
	})

	t.Run("unauthenticated returns 401", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/7501055300075", nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401, got %d", rec.Code)
		}
	})

	t.Run("valid product returns 200 with normalized DTO", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/7501055300075", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		if receivedUserAgent == "" {
			t.Fatalf("expected non-empty User-Agent sent to Open Food Facts")
		}

		var got struct {
			Barcode         string  `json:"barcode"`
			Name            string  `json:"name"`
			Brand           *string `json:"brand"`
			KcalPer100g     float64 `json:"kcal_per_100g"`
			ProteinGPer100g float64 `json:"protein_g_per_100g"`
			CarbsGPer100g   float64 `json:"carbs_g_per_100g"`
			FatGPer100g     float64 `json:"fat_g_per_100g"`
			ServingSize     *string `json:"serving_size"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode response: %v", err)
		}
		if got.Barcode != "7501055300075" || got.Name != "Yogurt Griego Natural" || got.KcalPer100g != 59 {
			t.Fatalf("unexpected payload: %+v", got)
		}
		if got.Brand == nil || *got.Brand != "Oikos" {
			t.Fatalf("expected brand Oikos, got %v", got.Brand)
		}
		if got.ServingSize == nil || *got.ServingSize != "150 g" {
			t.Fatalf("expected serving_size 150 g, got %v", got.ServingSize)
		}
	})

	t.Run("not found returns 404", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/0000000000000", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusNotFound {
			t.Fatalf("expected 404, got %d: %s", rec.Code, rec.Body.String())
		}
	})

	t.Run("invalid barcode format returns 400", func(t *testing.T) {
		for _, bad := range []string{"abc12345", "1234567", "123456789012345"} {
			req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/"+bad, nil)
			req.Header.Set("Authorization", "Bearer "+token)
			rec := httptest.NewRecorder()
			router.ServeHTTP(rec, req)
			if rec.Code != http.StatusBadRequest {
				t.Fatalf("expected 400 for %q, got %d: %s", bad, rec.Code, rec.Body.String())
			}
		}
	})

	t.Run("upstream timeout returns 504", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/9999999999999", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusGatewayTimeout {
			t.Fatalf("expected 504, got %d: %s", rec.Code, rec.Body.String())
		}
	})

	t.Run("incomplete product returns 200 with incomplete=true", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/7591234567890", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var got struct {
			Barcode    string `json:"barcode"`
			Name       string `json:"name"`
			Incomplete bool   `json:"incomplete"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode response: %v", err)
		}
		if !got.Incomplete || got.Name != "Harina de Maíz Local" {
			t.Fatalf("expected incomplete=true with product name, got %+v", got)
		}
	})

	t.Run("upstream 500 returns 502 without leaking internal details", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/barcode/5000000000000", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadGateway {
			t.Fatalf("expected 502, got %d: %s", rec.Code, rec.Body.String())
		}
	})
}

type fakeFrequentFoodRepo struct {
	items          []entity.FrequentFood
	err            error
	receivedUserID uuid.UUID
}

func (f *fakeFrequentFoodRepo) ListFrequentByUser(_ context.Context, userID uuid.UUID, limit int) ([]entity.FrequentFood, error) {
	f.receivedUserID = userID
	if f.err != nil {
		return nil, f.err
	}
	if limit < len(f.items) {
		return f.items[:limit], nil
	}
	return f.items, nil
}

type fakeLabelOCREstimator struct {
	result *entity.NutritionLabelOCR
	err    error
}

func (f *fakeLabelOCREstimator) ExtractNutritionLabel(_ context.Context, _ string, _ []byte) (*entity.NutritionLabelOCR, error) {
	if f.err != nil {
		return nil, f.err
	}
	return f.result, nil
}

func buildMultipartImageRequest(t *testing.T, url, fieldName, fileName string, content []byte) *http.Request {
	t.Helper()
	var buf bytes.Buffer
	mw := multipart.NewWriter(&buf)
	fw, err := mw.CreateFormFile(fieldName, fileName)
	if err != nil {
		t.Fatalf("create form file: %v", err)
	}
	if _, err := fw.Write(content); err != nil {
		t.Fatalf("write form file: %v", err)
	}
	if err := mw.Close(); err != nil {
		t.Fatalf("close multipart writer: %v", err)
	}
	req := httptest.NewRequest(http.MethodPost, url, &buf)
	req.Header.Set("Content-Type", mw.FormDataContentType())
	return req
}

func TestFoodsFrequentAndNutritionLabelOCRHTTP(t *testing.T) {
	jwt := security.NewJWTProvider("test-secret-key-at-least-32-bytes-long")
	userID := uuid.Must(uuid.NewV7())
	token, _, err := jwt.NewAccessToken(userID)
	if err != nil {
		t.Fatalf("generate token: %v", err)
	}

	grams := 150.0
	serving := "150 g"
	frequentRepo := &fakeFrequentFoodRepo{
		items: []entity.FrequentFood{
			{
				Name:         "Avena con leche",
				MealType:     entity.MealTypeBreakfast,
				Calories:     320,
				ProteinG:     14,
				CarbsG:       48,
				FatsG:        8,
				ServingLabel: &serving,
				LastGrams:    &grams,
				LogCount:     5,
				LastLoggedAt: time.Now().UTC(),
			},
		},
	}

	ocrStub := &fakeLabelOCREstimator{
		result: &entity.NutritionLabelOCR{
			KcalPer100g:     410,
			ProteinGPer100g: 11.5,
			CarbsGPer100g:   68.0,
			FatGPer100g:     9.5,
			ServingSize:     &serving,
			Confidence:      "high",
		},
	}

	foodRepo := &memFoodRepo{}
	favRepo := &memFavRepo{}
	router := fchttp.NewRouter(fchttp.Handlers{
		Health: &handler.HealthHandler{},
		Foods: handler.NewFoodsHandler(
			appnutrition.NewSearchFoodsUseCase(foodRepo),
			appnutrition.NewCreateFoodUseCase(foodRepo),
			appnutrition.NewListFavoriteMealsUseCase(favRepo),
			appnutrition.NewCreateFavoriteMealUseCase(favRepo),
			appnutrition.NewDeleteFavoriteMealUseCase(favRepo),
		).WithFrequentFoods(
			appnutrition.NewListFrequentFoodsUseCase(frequentRepo),
		).WithNutritionLabelOCR(
			appnutrition.NewExtractNutritionLabelUseCase(ocrStub),
		),
		Tokens: jwt,
	})

	validJPEG := []byte{0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 'J', 'F', 'I', 'F', 0x00}

	t.Run("frequent foods requires auth", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/frequent", nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401, got %d", rec.Code)
		}
	})

	t.Run("frequent foods returns user items", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/foods/frequent", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var got struct {
			Foods []struct {
				Name         string   `json:"name"`
				LastGrams    *float64 `json:"last_grams"`
				ServingLabel *string  `json:"serving_label"`
				LogCount     int      `json:"log_count"`
			} `json:"foods"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode response: %v", err)
		}
		if len(got.Foods) != 1 || got.Foods[0].Name != "Avena con leche" || got.Foods[0].LogCount != 5 {
			t.Fatalf("unexpected frequent foods: %+v", got.Foods)
		}
		if got.Foods[0].LastGrams == nil || *got.Foods[0].LastGrams != 150 {
			t.Fatalf("expected last_grams=150, got %v", got.Foods[0].LastGrams)
		}
		if frequentRepo.receivedUserID != userID {
			t.Fatalf("expected repository userID %s, got %s", userID, frequentRepo.receivedUserID)
		}
	})

	t.Run("nutrition label OCR requires auth", func(t *testing.T) {
		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "label.jpg", validJPEG)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("expected 401, got %d", rec.Code)
		}
	})

	t.Run("nutrition label OCR returns normalized macros", func(t *testing.T) {
		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "label.jpg", validJPEG)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var got struct {
			KcalPer100g     float64 `json:"kcal_per_100g"`
			ProteinGPer100g float64 `json:"protein_g_per_100g"`
			Confidence      string  `json:"confidence"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode ocr response: %v", err)
		}
		if got.KcalPer100g != 410 || got.ProteinGPer100g != 11.5 || got.Confidence != "high" {
			t.Fatalf("unexpected OCR payload: %+v", got)
		}
	})

	t.Run("nutrition label OCR rejects invalid mime type", func(t *testing.T) {
		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "notes.txt", []byte("plain text not an image"))
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnsupportedMediaType {
			t.Fatalf("expected 415, got %d: %s", rec.Code, rec.Body.String())
		}
	})

	t.Run("nutrition label OCR rejects oversized body", func(t *testing.T) {
		oversized := make([]byte, (5<<20)+128*1024)
		copy(oversized, validJPEG)
		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "huge.jpg", oversized)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusRequestEntityTooLarge {
			t.Fatalf("expected 413, got %d: %s", rec.Code, rec.Body.String())
		}
	})

	t.Run("nutrition label OCR hides upstream secret errors", func(t *testing.T) {
		ocrStub.err = fmt.Errorf("%w: upstream GEMINI_API_KEY=AIzaSecretLeak", domain.ErrAIEstimationFailed)
		defer func() { ocrStub.err = nil }()

		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "label.jpg", validJPEG)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusBadGateway {
			t.Fatalf("expected 502, got %d: %s", rec.Code, rec.Body.String())
		}
		if strings.Contains(rec.Body.String(), "AIzaSecretLeak") || strings.Contains(rec.Body.String(), "GEMINI_API_KEY") {
			t.Fatalf("response must not leak upstream error or API key: %s", rec.Body.String())
		}
	})

	t.Run("nutrition label OCR returns 503 when AI unavailable", func(t *testing.T) {
		ocrStub.err = domain.ErrAIServiceUnavailable
		defer func() { ocrStub.err = nil }()

		req := buildMultipartImageRequest(t, "/api/v1/foods/nutrition-label/ocr", "image", "label.jpg", validJPEG)
		req.Header.Set("Authorization", "Bearer "+token)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusServiceUnavailable {
			t.Fatalf("expected 503, got %d: %s", rec.Code, rec.Body.String())
		}
	})
}
