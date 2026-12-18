package ai

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"google.golang.org/genai"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/requestctx"
)

type geminiParsedFoodPayload struct {
	Items []geminiParsedFoodItem `json:"items"`
}

type geminiParsedFoodItem struct {
	Name       string  `json:"name"`
	Grams      float64 `json:"grams"`
	Kcal       float64 `json:"kcal"`
	ProteinG   float64 `json:"protein_g"`
	CarbsG     float64 `json:"carbs_g"`
	FatG       float64 `json:"fat_g"`
	Confidence string  `json:"confidence"`
}

// ParseMealText parses a natural-language meal description into structured food items using Gemini.
func (g *GeminiFoodEstimator) ParseMealText(ctx context.Context, text string) ([]entity.ParsedFoodItem, error) {
	if g.apiKey == "" {
		return nil, domain.ErrAIServiceUnavailable
	}
	trimmed := strings.TrimSpace(text)
	if trimmed == "" {
		return nil, domain.NewValidationError("text is required")
	}
	if utf8.RuneCountInString(trimmed) > entity.MaxParseMealTextRunes {
		return nil, domain.NewValidationError("text must be 500 characters or fewer")
	}

	start := time.Now()
	reqID := requestctx.RequestIDFromContext(ctx)
	baseAttrs := []any{
		"request_id", reqID,
		"model", g.model,
		"text_rune_count", utf8.RuneCountInString(trimmed),
		"feature", "food_text_parse",
	}

	reqCtx, cancel := context.WithTimeout(ctx, defaultVisionTimeout)
	defer cancel()

	client, err := g.getClient()
	if err != nil {
		g.logger.Error("gemini food text parse failed",
			append(baseAttrs,
				"stage", "client_init",
				"duration_ms", time.Since(start).Milliseconds(),
				"err", err,
			)...,
		)
		return nil, fmt.Errorf("%w: init gemini client: %w", domain.ErrAIEstimationFailed, err)
	}

	contents := []*genai.Content{
		{
			Role: "user",
			Parts: []*genai.Part{
				{Text: buildFoodTextParsePrompt(trimmed)},
			},
		},
	}

	config := &genai.GenerateContentConfig{
		ResponseMIMEType: "application/json",
		ResponseSchema: &genai.Schema{
			Type: genai.TypeObject,
			Properties: map[string]*genai.Schema{
				"items": {
					Type: genai.TypeArray,
					Items: &genai.Schema{
						Type: genai.TypeObject,
						Properties: map[string]*genai.Schema{
							"name":       {Type: genai.TypeString, Description: "Clear food item name in Spanish"},
							"grams":      {Type: genai.TypeNumber, Description: "Estimated portion weight in grams"},
							"kcal":       {Type: genai.TypeNumber, Description: "Estimated kilocalories for that portion"},
							"protein_g":  {Type: genai.TypeNumber, Description: "Estimated protein grams for that portion"},
							"carbs_g":    {Type: genai.TypeNumber, Description: "Estimated carbohydrate grams for that portion"},
							"fat_g":      {Type: genai.TypeNumber, Description: "Estimated fat grams for that portion"},
							"confidence": {Type: genai.TypeString, Enum: []string{"low", "medium", "high"}},
						},
						Required: []string{"name", "grams", "kcal", "protein_g", "carbs_g", "fat_g", "confidence"},
					},
				},
			},
			Required: []string{"items"},
		},
		Temperature: genai.Ptr[float32](0.1),
	}

	resp, err := client.Models.GenerateContent(reqCtx, g.model, contents, config)
	if err != nil {
		errAttrs := append(baseAttrs,
			"stage", "generate_content",
			"duration_ms", time.Since(start).Milliseconds(),
			"err", err,
		)
		var apiErr *genai.APIError
		if errors.As(err, &apiErr) {
			errAttrs = append(errAttrs, "api_code", apiErr.Code, "api_status", apiErr.Status)
		}
		g.logger.Error("gemini food text parse failed", errAttrs...)
		return nil, fmt.Errorf("%w: generate content: %w", domain.ErrAIEstimationFailed, err)
	}

	if resp == nil || len(resp.Candidates) == 0 {
		g.logger.Error("gemini food text parse failed",
			append(baseAttrs,
				"stage", "empty_response",
				"duration_ms", time.Since(start).Milliseconds(),
				"err", "empty response or no candidates",
			)...,
		)
		return nil, fmt.Errorf("%w: empty response", domain.ErrAIEstimationFailed)
	}

	rawText := resp.Text()
	if strings.TrimSpace(rawText) == "" {
		g.logger.Error("gemini food text parse failed",
			append(baseAttrs,
				"stage", "empty_response",
				"duration_ms", time.Since(start).Milliseconds(),
				"err", "empty text output",
			)...,
		)
		return nil, fmt.Errorf("%w: empty text output", domain.ErrAIEstimationFailed)
	}

	items, err := parseAndClampFoodTextItems(rawText)
	if err != nil {
		g.logJSONParseFailure(baseAttrs, rawText, time.Since(start), err)
		return nil, err
	}

	g.logger.Info("gemini food text parse succeeded",
		append(baseAttrs,
			"stage", "success",
			"duration_ms", time.Since(start).Milliseconds(),
			"items_count", len(items),
		)...,
	)
	return items, nil
}

func buildFoodTextParsePrompt(text string) string {
	return fmt.Sprintf(`You are a clinical nutritionist AI assistant.
Parse the following natural-language meal description into individual food items with realistic portion weights (in grams) and nutritional estimates (kcal, protein_g, carbs_g, fat_g) for those portions.
Write item names clearly in Spanish.
If the user omits exact weights, infer standard realistic portions (e.g., 1 arepa ~120g, 1 huevo ~55g, 1 taza de arroz ~150g).
Return ONLY valid JSON matching the schema.

Meal description: %q`, text)
}

func stripMarkdownCodeFence(raw string) string {
	cleaned := strings.TrimSpace(raw)
	if strings.HasPrefix(cleaned, "```") {
		if idx := strings.Index(cleaned, "\n"); idx != -1 {
			cleaned = cleaned[idx+1:]
		}
		if endIdx := strings.LastIndex(cleaned, "```"); endIdx != -1 {
			cleaned = cleaned[:endIdx]
		}
	}
	return strings.TrimSpace(cleaned)
}

func parseAndClampFoodTextItems(raw string) ([]entity.ParsedFoodItem, error) {
	cleaned := stripMarkdownCodeFence(raw)
	var payload geminiParsedFoodPayload
	if err := json.Unmarshal([]byte(cleaned), &payload); err != nil {
		return nil, fmt.Errorf("%w: invalid json: %w", domain.ErrAIEstimationFailed, err)
	}

	items := make([]entity.ParsedFoodItem, 0, len(payload.Items))
	for _, rawItem := range payload.Items {
		name := strings.TrimSpace(rawItem.Name)
		if name == "" {
			continue
		}
		if utf8.RuneCountInString(name) > entity.MaxMealNameRunes {
			name = truncateRunes(name, entity.MaxMealNameRunes)
		}
		confidence := strings.ToLower(strings.TrimSpace(rawItem.Confidence))
		switch confidence {
		case "low", "medium", "high":
		default:
			confidence = "medium"
		}
		items = append(items, entity.ParsedFoodItem{
			Name:       name,
			Grams:      clampRound2(rawItem.Grams, 0, 5000),
			Kcal:       clampRound2(rawItem.Kcal, entity.MinCalories, entity.MaxCalories),
			ProteinG:   clampRound2(rawItem.ProteinG, entity.MinProteinG, entity.MaxProteinG),
			CarbsG:     clampRound2(rawItem.CarbsG, entity.MinCarbsG, entity.MaxCarbsG),
			FatG:       clampRound2(rawItem.FatG, entity.MinFatsG, entity.MaxFatsG),
			Confidence: confidence,
		})
	}
	if len(items) == 0 {
		return nil, fmt.Errorf("%w: no food items parsed", domain.ErrAIEstimationFailed)
	}
	return items, nil
}

func clampRound2(v, minV, maxV float64) float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) {
		return minV
	}
	if v < minV {
		return minV
	}
	if v > maxV {
		return maxV
	}
	return math.Round(v*100) / 100
}
