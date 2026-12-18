package ai

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"

	"google.golang.org/genai"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/requestctx"
)

type geminiLabelOCRPayload struct {
	KcalPer100g     float64 `json:"kcal_per_100g"`
	ProteinGPer100g float64 `json:"protein_g_per_100g"`
	CarbsGPer100g   float64 `json:"carbs_g_per_100g"`
	FatGPer100g     float64 `json:"fat_g_per_100g"`
	ServingSize     string  `json:"serving_size"`
	Confidence      string  `json:"confidence"`
}

// ExtractNutritionLabel sends a nutrition-facts label photo to Gemini Vision and returns normalized per-100g macros.
func (g *GeminiFoodEstimator) ExtractNutritionLabel(
	ctx context.Context,
	mimeType string,
	imageBytes []byte,
) (*entity.NutritionLabelOCR, error) {
	if g.apiKey == "" {
		return nil, domain.ErrAIServiceUnavailable
	}
	if len(imageBytes) == 0 {
		return nil, domain.NewValidationError("image is required")
	}

	start := time.Now()
	reqID := requestctx.RequestIDFromContext(ctx)
	baseAttrs := []any{
		"request_id", reqID,
		"model", g.model,
		"mime_type", mimeType,
		"image_bytes_len", len(imageBytes),
		"feature", "nutrition_label_ocr",
	}

	reqCtx, cancel := context.WithTimeout(ctx, defaultVisionTimeout)
	defer cancel()

	client, err := g.getClient()
	if err != nil {
		g.logger.Error("gemini nutrition label ocr failed",
			append(baseAttrs,
				"stage", "client_init",
				"duration_ms", time.Since(start).Milliseconds(),
				"err", err,
			)...,
		)
		return nil, fmt.Errorf("%w: init gemini client: %w", domain.ErrAIEstimationFailed, err)
	}

	parts := []*genai.Part{
		{Text: buildLabelOCRPrompt()},
		{InlineData: &genai.Blob{Data: imageBytes, MIMEType: mimeType}},
	}
	contents := []*genai.Content{
		{Role: "user", Parts: parts},
	}

	config := &genai.GenerateContentConfig{
		ResponseMIMEType: "application/json",
		ResponseSchema: &genai.Schema{
			Type: genai.TypeObject,
			Properties: map[string]*genai.Schema{
				"kcal_per_100g":      {Type: genai.TypeNumber, Description: "Normalized kilocalories per 100g or 100ml"},
				"protein_g_per_100g": {Type: genai.TypeNumber, Description: "Normalized protein grams per 100g or 100ml"},
				"carbs_g_per_100g":   {Type: genai.TypeNumber, Description: "Normalized carbohydrate grams per 100g or 100ml"},
				"fat_g_per_100g":     {Type: genai.TypeNumber, Description: "Normalized fat grams per 100g or 100ml"},
				"serving_size":       {Type: genai.TypeString, Description: "Detected serving size label (e.g., '30 g' or '250 ml'), empty if not shown"},
				"confidence":         {Type: genai.TypeString, Enum: []string{"low", "medium", "high"}},
			},
			Required: []string{
				"kcal_per_100g",
				"protein_g_per_100g",
				"carbs_g_per_100g",
				"fat_g_per_100g",
				"serving_size",
				"confidence",
			},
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
		g.logger.Error("gemini nutrition label ocr failed", errAttrs...)
		return nil, fmt.Errorf("%w: generate content: %w", domain.ErrAIEstimationFailed, err)
	}

	if resp == nil || len(resp.Candidates) == 0 {
		g.logger.Error("gemini nutrition label ocr failed",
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
		g.logger.Error("gemini nutrition label ocr failed",
			append(baseAttrs,
				"stage", "empty_response",
				"duration_ms", time.Since(start).Milliseconds(),
				"err", "empty text output",
			)...,
		)
		return nil, fmt.Errorf("%w: empty text output", domain.ErrAIEstimationFailed)
	}

	parsed, err := parseAndClampLabelOCR(rawText)
	if err != nil {
		g.logJSONParseFailure(baseAttrs, rawText, time.Since(start), err)
		return nil, err
	}

	g.logger.Info("gemini nutrition label ocr succeeded",
		append(baseAttrs,
			"stage", "success",
			"duration_ms", time.Since(start).Milliseconds(),
			"kcal_per_100g", parsed.KcalPer100g,
			"confidence", parsed.Confidence,
		)...,
	)
	return parsed, nil
}

func buildLabelOCRPrompt() string {
	return "Read the nutrition facts label in this image and return strictly JSON matching the schema. " +
		"Normalize all values to per 100g (or 100ml). If the label only shows values per serving and states " +
		"the serving size in grams or milliliters (e.g., 30g or 250ml), convert each value proportionally to per 100g/100ml. " +
		"Include the detected serving_size string if present (e.g., '30 g'), otherwise empty string. " +
		"Set confidence to 'high', 'medium', or 'low' based on label legibility."
}

func parseAndClampLabelOCR(raw string) (*entity.NutritionLabelOCR, error) {
	cleaned := strings.TrimSpace(raw)
	cleaned = strings.TrimPrefix(cleaned, "```json")
	cleaned = strings.TrimPrefix(cleaned, "```")
	cleaned = strings.TrimSuffix(cleaned, "```")
	cleaned = strings.TrimSpace(cleaned)

	var p geminiLabelOCRPayload
	if err := json.Unmarshal([]byte(cleaned), &p); err != nil {
		return nil, fmt.Errorf("%w: invalid json output", domain.ErrAIEstimationFailed)
	}

	var serving *string
	if trimmed := strings.TrimSpace(p.ServingSize); trimmed != "" {
		serving = &trimmed
	}

	conf := strings.ToLower(strings.TrimSpace(p.Confidence))
	switch conf {
	case "high", "medium", "low":
	default:
		conf = "low"
	}

	return &entity.NutritionLabelOCR{
		KcalPer100g:     clampRange(p.KcalPer100g, 0, entity.MaxCaloriesPer100g),
		ProteinGPer100g: clampRange(p.ProteinGPer100g, 0, entity.MaxMacroPer100g),
		CarbsGPer100g:   clampRange(p.CarbsGPer100g, 0, entity.MaxMacroPer100g),
		FatGPer100g:     clampRange(p.FatGPer100g, 0, entity.MaxMacroPer100g),
		ServingSize:     serving,
		Confidence:      conf,
	}, nil
}

func clampRange(v, minVal, maxVal float64) float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) || v < minVal {
		return minVal
	}
	if v > maxVal {
		return maxVal
	}
	return math.Round(v*10) / 10
}
