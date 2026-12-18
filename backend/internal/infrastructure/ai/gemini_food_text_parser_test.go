package ai

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"google.golang.org/genai"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

func newTestGeminiEstimatorWithServer(t *testing.T, server *httptest.Server) *GeminiFoodEstimator {
	t.Helper()
	est := NewGeminiFoodEstimator("test-secret-api-key", "gemini-3.5-flash-lite")
	est.httpClient = server.Client()
	est.clientFactory = func(ctx context.Context, cfg *genai.ClientConfig) (*genai.Client, error) {
		cfg.HTTPOptions = genai.HTTPOptions{
			BaseURL: server.URL + "/",
		}
		return genai.NewClient(ctx, cfg)
	}
	return est
}

func TestParseMealText_ValidViaHTTPTestServer(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		resp := map[string]any{
			"candidates": []map[string]any{
				{
					"content": map[string]any{
						"role": "model",
						"parts": []map[string]any{
							{
								"text": `{"items":[{"name":"Arepa asada","grams":120,"kcal":260,"protein_g":6.5,"carbs_g":48,"fat_g":3.5,"confidence":"high"},{"name":"Queso blanco","grams":40,"kcal":110,"protein_g":7.2,"carbs_g":1.2,"fat_g":8.5,"confidence":"medium"}]}`,
							},
						},
					},
				},
			},
		}
		_ = json.NewEncoder(w).Encode(resp)
	}))
	defer srv.Close()

	est := newTestGeminiEstimatorWithServer(t, srv)
	items, err := est.ParseMealText(context.Background(), "Me comí una arepa asada con queso blanco")
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if len(items) != 2 {
		t.Fatalf("expected 2 items, got %d", len(items))
	}
	if items[0].Name != "Arepa asada" || items[0].Grams != 120 || items[0].Kcal != 260 || items[0].Confidence != "high" {
		t.Fatalf("unexpected first item: %+v", items[0])
	}
	if items[1].Name != "Queso blanco" || items[1].ProteinG != 7.2 || items[1].Confidence != "medium" {
		t.Fatalf("unexpected second item: %+v", items[1])
	}
}

func TestParseMealText_ValidationAndMissingKey(t *testing.T) {
	estNoKey := NewGeminiFoodEstimator("", "")
	if _, err := estNoKey.ParseMealText(context.Background(), "pollo con arroz"); !errors.Is(err, domain.ErrAIServiceUnavailable) {
		t.Fatalf("expected ErrAIServiceUnavailable, got %v", err)
	}

	est := NewGeminiFoodEstimator("test-key", "")
	if _, err := est.ParseMealText(context.Background(), "   "); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for empty text, got %v", err)
	}

	oversized := strings.Repeat("a", 501)
	if _, err := est.ParseMealText(context.Background(), oversized); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected ErrValidation for oversized text, got %v", err)
	}
}

func TestParseMealText_UpstreamFailureDoesNotLeakKey(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
		_, _ = w.Write([]byte(`{"error":{"message":"internal upstream error"}}`))
	}))
	defer srv.Close()

	est := newTestGeminiEstimatorWithServer(t, srv)
	_, err := est.ParseMealText(context.Background(), "2 huevos revueltos")
	if !errors.Is(err, domain.ErrAIEstimationFailed) {
		t.Fatalf("expected ErrAIEstimationFailed, got %v", err)
	}
	if strings.Contains(err.Error(), "test-secret-api-key") {
		t.Fatalf("error leaked API key: %v", err)
	}
}

func TestParseAndClampFoodTextItems(t *testing.T) {
	raw := "```json\n" + `{"items":[{"name":"Arroz blanco","grams":150,"kcal":195,"protein_g":-3,"carbs_g":42.5,"fat_g":0.5,"confidence":"unknown"}]}` + "\n```"
	items, err := parseAndClampFoodTextItems(raw)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(items) != 1 {
		t.Fatalf("expected 1 item, got %d", len(items))
	}
	if items[0].ProteinG != 0 {
		t.Fatalf("expected clamped protein_g 0, got %v", items[0].ProteinG)
	}
	if items[0].Confidence != "medium" {
		t.Fatalf("expected fallback confidence 'medium', got %q", items[0].Confidence)
	}
}
