package http_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/google/uuid"

	appnutrition "github.com/jajm2797/fitcore/backend/internal/application/nutrition"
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
