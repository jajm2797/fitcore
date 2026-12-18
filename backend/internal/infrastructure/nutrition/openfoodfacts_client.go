// Package nutrition provides infrastructure adapters for external nutrition data sources.
package nutrition

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

const (
	defaultOpenFoodFactsBaseURL = "https://world.openfoodfacts.org"
	defaultUserAgent            = "FitCore/1.0 (+https://fitcore.app)"
	defaultLookupTimeout        = 8 * time.Second
)

// OpenFoodFactsClient queries the Open Food Facts v2 API by barcode.
type OpenFoodFactsClient struct {
	baseURL    string
	httpClient *http.Client
	userAgent  string
}

// OpenFoodFactsOption configures an OpenFoodFactsClient.
type OpenFoodFactsOption func(*OpenFoodFactsClient)

// WithOpenFoodFactsBaseURL overrides the base URL (useful for httptest servers).
func WithOpenFoodFactsBaseURL(baseURL string) OpenFoodFactsOption {
	return func(c *OpenFoodFactsClient) {
		trimmed := strings.TrimRight(strings.TrimSpace(baseURL), "/")
		if trimmed != "" {
			c.baseURL = trimmed
		}
	}
}

// WithOpenFoodFactsHTTPClient overrides the HTTP client (useful for custom timeouts in tests).
func WithOpenFoodFactsHTTPClient(client *http.Client) OpenFoodFactsOption {
	return func(c *OpenFoodFactsClient) {
		if client != nil {
			c.httpClient = client
		}
	}
}

// NewOpenFoodFactsClient constructs an OpenFoodFactsClient with an 8s timeout and FitCore User-Agent.
func NewOpenFoodFactsClient(opts ...OpenFoodFactsOption) *OpenFoodFactsClient {
	c := &OpenFoodFactsClient{
		baseURL:    defaultOpenFoodFactsBaseURL,
		httpClient: &http.Client{Timeout: defaultLookupTimeout},
		userAgent:  defaultUserAgent,
	}
	for _, opt := range opts {
		opt(c)
	}
	return c
}

type openFoodFactsResponse struct {
	Status  int                   `json:"status"`
	Product *openFoodFactsProduct `json:"product"`
}

type openFoodFactsProduct struct {
	ProductName   string                 `json:"product_name"`
	ProductNameEs string                 `json:"product_name_es"`
	ProductNameEn string                 `json:"product_name_en"`
	GenericName   string                 `json:"generic_name"`
	Brands        string                 `json:"brands"`
	ServingSize   string                 `json:"serving_size"`
	Nutriments    openFoodFactsNutriments `json:"nutriments"`
}

type openFoodFactsNutriments struct {
	EnergyKcal100g    *float64 `json:"energy-kcal_100g"`
	EnergyKcal        *float64 `json:"energy-kcal"`
	EnergyKJ100g      *float64 `json:"energy-kj_100g"`
	Proteins100g      *float64 `json:"proteins_100g"`
	Carbohydrates100g *float64 `json:"carbohydrates_100g"`
	Fat100g           *float64 `json:"fat_100g"`
}

// LookupByBarcode fetches and normalizes product nutrition data from Open Food Facts.
func (c *OpenFoodFactsClient) LookupByBarcode(ctx context.Context, code string) (*entity.BarcodeFood, error) {
	url := fmt.Sprintf("%s/api/v2/product/%s.json", c.baseURL, code)
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, fmt.Errorf("%w: build request: %v", domain.ErrUpstreamUnavailable, err)
	}
	req.Header.Set("User-Agent", c.userAgent)
	req.Header.Set("Accept", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		if isTimeoutErr(ctx, err) {
			return nil, fmt.Errorf("%w: openfoodfacts timeout", domain.ErrUpstreamTimeout)
		}
		return nil, fmt.Errorf("%w: openfoodfacts request failed", domain.ErrUpstreamUnavailable)
	}
	defer resp.Body.Close()

	if resp.StatusCode == http.StatusNotFound {
		return nil, domain.ErrBarcodeFoodNotFound
	}
	if resp.StatusCode == http.StatusGatewayTimeout || resp.StatusCode == http.StatusRequestTimeout {
		return nil, fmt.Errorf("%w: openfoodfacts status %d", domain.ErrUpstreamTimeout, resp.StatusCode)
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return nil, fmt.Errorf("%w: openfoodfacts status %d", domain.ErrUpstreamUnavailable, resp.StatusCode)
	}

	var payload openFoodFactsResponse
	if err := json.NewDecoder(io.LimitReader(resp.Body, 2<<20)).Decode(&payload); err != nil {
		return nil, fmt.Errorf("%w: invalid upstream json", domain.ErrUpstreamUnavailable)
	}
	if payload.Status == 0 || payload.Product == nil {
		return nil, domain.ErrBarcodeFoodNotFound
	}

	name := firstNonEmpty(
		payload.Product.ProductNameEs,
		payload.Product.ProductName,
		payload.Product.ProductNameEn,
		payload.Product.GenericName,
		payload.Product.Brands,
	)
	if name == "" {
		return nil, domain.ErrBarcodeFoodNotFound
	}

	var brand *string
	if b := strings.TrimSpace(payload.Product.Brands); b != "" {
		brand = &b
	}
	var servingSize *string
	if s := strings.TrimSpace(payload.Product.ServingSize); s != "" {
		servingSize = &s
	}

	n := payload.Product.Nutriments
	hasCalories := n.EnergyKcal100g != nil || n.EnergyKcal != nil || n.EnergyKJ100g != nil
	hasAnyMacro := n.Proteins100g != nil || n.Carbohydrates100g != nil || n.Fat100g != nil
	incomplete := !hasCalories || !hasAnyMacro

	kcal := floatValue(n.EnergyKcal100g)
	if kcal == 0 && n.EnergyKcal != nil {
		kcal = *n.EnergyKcal
	}
	if kcal == 0 && n.EnergyKJ100g != nil {
		kcal = *n.EnergyKJ100g / 4.184
	}

	return &entity.BarcodeFood{
		Barcode:         code,
		Name:            name,
		Brand:           brand,
		KcalPer100g:     kcal,
		ProteinGPer100g: floatValue(n.Proteins100g),
		CarbsGPer100g:   floatValue(n.Carbohydrates100g),
		FatGPer100g:     floatValue(n.Fat100g),
		ServingSize:     servingSize,
		Incomplete:      incomplete,
	}, nil
}

func isTimeoutErr(ctx context.Context, err error) bool {
	if errors.Is(err, context.DeadlineExceeded) || errors.Is(ctx.Err(), context.DeadlineExceeded) {
		return true
	}
	var netErr net.Error
	return errors.As(err, &netErr) && netErr.Timeout()
}

func firstNonEmpty(values ...string) string {
	for _, v := range values {
		if trimmed := strings.TrimSpace(v); trimmed != "" {
			return trimmed
		}
	}
	return ""
}

func floatValue(v *float64) float64 {
	if v == nil {
		return 0
	}
	return *v
}
