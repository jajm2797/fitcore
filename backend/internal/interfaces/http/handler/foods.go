package handler

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type foodSearcher interface {
	Execute(ctx context.Context, userID uuid.UUID, query string, limit int) ([]entity.Food, error)
}

type foodCreator interface {
	Execute(ctx context.Context, in nutrition.CreateFoodInput) (*entity.Food, error)
}

type favoriteMealsLister interface {
	Execute(ctx context.Context, userID uuid.UUID) ([]entity.FavoriteMeal, error)
}

type favoriteMealCreator interface {
	Execute(ctx context.Context, in nutrition.CreateFavoriteMealInput) (*entity.FavoriteMeal, error)
}

type favoriteMealDeleter interface {
	Execute(ctx context.Context, userID, favoriteID uuid.UUID) error
}

type barcodeFoodLooker interface {
	Execute(ctx context.Context, code string) (*entity.BarcodeFood, error)
}

// FoodsHandler exposes food catalog search/creation and favorite meal endpoints.
type FoodsHandler struct {
	searchFoods    foodSearcher
	createFood     foodCreator
	listFavorites  favoriteMealsLister
	createFavorite favoriteMealCreator
	deleteFavorite favoriteMealDeleter
	lookupBarcode  barcodeFoodLooker
}

// WithBarcodeLookup attaches the barcode lookup use case to FoodsHandler.
func (h *FoodsHandler) WithBarcodeLookup(lookup barcodeFoodLooker) *FoodsHandler {
	h.lookupBarcode = lookup
	return h
}

// NewFoodsHandler constructs a FoodsHandler.
func NewFoodsHandler(
	searchFoods foodSearcher,
	createFood foodCreator,
	listFavorites favoriteMealsLister,
	createFavorite favoriteMealCreator,
	deleteFavorite favoriteMealDeleter,
) *FoodsHandler {
	return &FoodsHandler{
		searchFoods:    searchFoods,
		createFood:     createFood,
		listFavorites:  listFavorites,
		createFavorite: createFavorite,
		deleteFavorite: deleteFavorite,
	}
}

type foodDTO struct {
	ID              string    `json:"id"`
	UserID          *string   `json:"user_id,omitempty"`
	Name            string    `json:"name"`
	Brand           *string   `json:"brand,omitempty"`
	CaloriesPer100g float64   `json:"calories_per_100g"`
	ProteinPer100g  float64   `json:"protein_per_100g"`
	CarbsPer100g    float64   `json:"carbs_per_100g"`
	FatPer100g      float64   `json:"fat_per_100g"`
	IsFavorite      bool      `json:"is_favorite"`
	Source          string    `json:"source"`
	CreatedAt       time.Time `json:"created_at"`
}

func toFoodDTO(f entity.Food) foodDTO {
	var uid *string
	if f.UserID != nil {
		s := f.UserID.String()
		uid = &s
	}
	return foodDTO{
		ID:              f.ID.String(),
		UserID:          uid,
		Name:            f.Name,
		Brand:           f.Brand,
		CaloriesPer100g: f.CaloriesPer100g,
		ProteinPer100g:  f.ProteinPer100g,
		CarbsPer100g:    f.CarbsPer100g,
		FatPer100g:      f.FatPer100g,
		IsFavorite:      f.IsFavorite,
		Source:          string(f.Source),
		CreatedAt:       f.CreatedAt,
	}
}

type favoriteMealDTO struct {
	ID        string    `json:"id"`
	UserID    string    `json:"user_id"`
	MealType  string    `json:"meal_type"`
	Name      string    `json:"name"`
	Calories  float64   `json:"calories"`
	ProteinG  float64   `json:"protein_g"`
	CarbsG    float64   `json:"carbs_g"`
	FatsG     float64   `json:"fats_g"`
	CreatedAt time.Time `json:"created_at"`
}

func toFavoriteMealDTO(f entity.FavoriteMeal) favoriteMealDTO {
	return favoriteMealDTO{
		ID:        f.ID.String(),
		UserID:    f.UserID.String(),
		MealType:  string(f.MealType),
		Name:      f.Name,
		Calories:  f.Calories,
		ProteinG:  f.ProteinG,
		CarbsG:    f.CarbsG,
		FatsG:     f.FatsG,
		CreatedAt: f.CreatedAt,
	}
}

// SearchFoods handles GET /api/v1/foods?q=<query>&limit=25.
func (h *FoodsHandler) SearchFoods(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	query := r.URL.Query().Get("q")
	limit := nutrition.DefaultFoodSearchLimit
	if rawLimit := strings.TrimSpace(r.URL.Query().Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil || parsed <= 0 {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "limit must be a positive integer")
			return
		}
		limit = parsed
	}

	foods, err := h.searchFoods.Execute(r.Context(), userID, query, limit)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	items := make([]foodDTO, 0, len(foods))
	for _, f := range foods {
		items = append(items, toFoodDTO(f))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"foods": items})
}

// CreateFood handles POST /api/v1/foods.
func (h *FoodsHandler) CreateFood(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		Name            string  `json:"name"`
		Brand           *string `json:"brand"`
		CaloriesPer100g float64 `json:"calories_per_100g"`
		ProteinPer100g  float64 `json:"protein_per_100g"`
		CarbsPer100g    float64 `json:"carbs_per_100g"`
		FatPer100g      float64 `json:"fat_per_100g"`
		IsFavorite      bool    `json:"is_favorite"`
	}
	if !decode(w, r, &req) {
		return
	}

	created, err := h.createFood.Execute(r.Context(), nutrition.CreateFoodInput{
		UserID:          userID,
		Name:            req.Name,
		Brand:           req.Brand,
		CaloriesPer100g: req.CaloriesPer100g,
		ProteinPer100g:  req.ProteinPer100g,
		CarbsPer100g:    req.CarbsPer100g,
		FatPer100g:      req.FatPer100g,
		IsFavorite:      req.IsFavorite,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusCreated, toFoodDTO(*created))
}

// ListFavorites handles GET /api/v1/nutrition/favorites.
func (h *FoodsHandler) ListFavorites(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	favorites, err := h.listFavorites.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	items := make([]favoriteMealDTO, 0, len(favorites))
	for _, fav := range favorites {
		items = append(items, toFavoriteMealDTO(fav))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"favorites": items})
}

// CreateFavorite handles POST /api/v1/nutrition/favorites.
func (h *FoodsHandler) CreateFavorite(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		MealType string  `json:"meal_type"`
		Name     string  `json:"name"`
		Calories float64 `json:"calories"`
		ProteinG float64 `json:"protein_g"`
		CarbsG   float64 `json:"carbs_g"`
		FatsG    float64 `json:"fats_g"`
	}
	if !decode(w, r, &req) {
		return
	}

	created, err := h.createFavorite.Execute(r.Context(), nutrition.CreateFavoriteMealInput{
		UserID:   userID,
		MealType: entity.MealType(strings.TrimSpace(req.MealType)),
		Name:     req.Name,
		Calories: req.Calories,
		ProteinG: req.ProteinG,
		CarbsG:   req.CarbsG,
		FatsG:    req.FatsG,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusCreated, toFavoriteMealDTO(*created))
}

// DeleteFavorite handles DELETE /api/v1/nutrition/favorites/{id}.
func (h *FoodsHandler) DeleteFavorite(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	favID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid favorite id")
		return
	}

	if err := h.deleteFavorite.Execute(r.Context(), userID, favID); err != nil {
		writeDomainError(w, err)
		return
	}

	w.WriteHeader(http.StatusNoContent)
}

type barcodeFoodDTO struct {
	Barcode         string  `json:"barcode"`
	Name            string  `json:"name"`
	Brand           *string `json:"brand,omitempty"`
	KcalPer100g     float64 `json:"kcal_per_100g"`
	ProteinGPer100g float64 `json:"protein_g_per_100g"`
	CarbsGPer100g   float64 `json:"carbs_g_per_100g"`
	FatGPer100g     float64 `json:"fat_g_per_100g"`
	ServingSize     *string `json:"serving_size,omitempty"`
}

// LookupByBarcode handles GET /api/v1/foods/barcode/{code}.
func (h *FoodsHandler) LookupByBarcode(w http.ResponseWriter, r *http.Request) {
	if _, ok := middleware.UserIDFromContext(r.Context()); !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}
	if h.lookupBarcode == nil {
		httpx.WriteError(w, http.StatusServiceUnavailable, "service_unavailable", "barcode lookup is not configured")
		return
	}

	code := chi.URLParam(r, "code")
	food, err := h.lookupBarcode.Execute(r.Context(), code)
	if err != nil {
		switch {
		case errors.Is(err, domain.ErrValidation):
			writeDomainError(w, err)
		case errors.Is(err, domain.ErrBarcodeFoodNotFound):
			httpx.WriteError(w, http.StatusNotFound, "not_found", "product not found for barcode")
		case errors.Is(err, domain.ErrUpstreamTimeout):
			httpx.WriteError(w, http.StatusGatewayTimeout, "upstream_timeout", "food database request timed out")
		case errors.Is(err, domain.ErrUpstreamUnavailable):
			httpx.WriteError(w, http.StatusBadGateway, "upstream_unavailable", "food database is temporarily unavailable")
		default:
			httpx.WriteError(w, http.StatusInternalServerError, "internal_error", "unexpected server error")
		}
		return
	}

	httpx.WriteJSON(w, http.StatusOK, barcodeFoodDTO{
		Barcode:         food.Barcode,
		Name:            food.Name,
		Brand:           food.Brand,
		KcalPer100g:     food.KcalPer100g,
		ProteinGPer100g: food.ProteinGPer100g,
		CarbsGPer100g:   food.CarbsGPer100g,
		FatGPer100g:     food.FatGPer100g,
		ServingSize:     food.ServingSize,
	})
}
