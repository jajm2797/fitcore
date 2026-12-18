package handler

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type recipeCreator interface {
	Execute(ctx context.Context, in nutrition.SaveRecipeInput) (*entity.Recipe, error)
}

type recipesLister interface {
	Execute(ctx context.Context, userID uuid.UUID) ([]entity.Recipe, error)
}

type recipeGetter interface {
	Execute(ctx context.Context, userID, recipeID uuid.UUID) (*entity.Recipe, error)
}

type recipeUpdater interface {
	Execute(ctx context.Context, in nutrition.SaveRecipeInput) (*entity.Recipe, error)
}

type recipeDeleter interface {
	Execute(ctx context.Context, userID, recipeID uuid.UUID) error
}

type recipeLogger interface {
	Execute(ctx context.Context, in nutrition.LogRecipeInput) (*entity.MealLog, error)
}

// RecipesHandler exposes user recipe CRUD and recipe-to-meal-log endpoints.
type RecipesHandler struct {
	create recipeCreator
	list   recipesLister
	get    recipeGetter
	update recipeUpdater
	delete recipeDeleter
	log    recipeLogger
}

// NewRecipesHandler constructs a RecipesHandler.
func NewRecipesHandler(
	create recipeCreator,
	list recipesLister,
	get recipeGetter,
	update recipeUpdater,
	delete recipeDeleter,
	log recipeLogger,
) *RecipesHandler {
	return &RecipesHandler{
		create: create,
		list:   list,
		get:    get,
		update: update,
		delete: delete,
		log:    log,
	}
}

type recipeIngredientDTO struct {
	ID       string  `json:"id"`
	Name     string  `json:"name"`
	Grams    float64 `json:"grams"`
	Kcal     float64 `json:"kcal"`
	ProteinG float64 `json:"protein_g"`
	CarbsG   float64 `json:"carbs_g"`
	FatG     float64 `json:"fat_g"`
}

type recipeMacrosDTO struct {
	Kcal     float64 `json:"kcal"`
	ProteinG float64 `json:"protein_g"`
	CarbsG   float64 `json:"carbs_g"`
	FatG     float64 `json:"fat_g"`
}

type recipeDTO struct {
	ID          string                `json:"id"`
	UserID      string                `json:"user_id"`
	Name        string                `json:"name"`
	Servings    float64               `json:"servings"`
	Total       recipeMacrosDTO       `json:"total_macros"`
	PerServing  recipeMacrosDTO       `json:"per_serving_macros"`
	Ingredients []recipeIngredientDTO `json:"ingredients"`
	CreatedAt   time.Time             `json:"created_at"`
	UpdatedAt   time.Time             `json:"updated_at"`
}

func toRecipeDTO(r entity.Recipe) recipeDTO {
	total := r.TotalMacros()
	perServing := r.PerServingMacros()
	ingredients := make([]recipeIngredientDTO, 0, len(r.Ingredients))
	for _, ing := range r.Ingredients {
		ingredients = append(ingredients, recipeIngredientDTO{
			ID:       ing.ID.String(),
			Name:     ing.Name,
			Grams:    ing.Grams,
			Kcal:     ing.Kcal,
			ProteinG: ing.ProteinG,
			CarbsG:   ing.CarbsG,
			FatG:     ing.FatG,
		})
	}
	return recipeDTO{
		ID:       r.ID.String(),
		UserID:   r.UserID.String(),
		Name:     r.Name,
		Servings: r.Servings,
		Total: recipeMacrosDTO{
			Kcal:     total.Kcal,
			ProteinG: total.ProteinG,
			CarbsG:   total.CarbsG,
			FatG:     total.FatG,
		},
		PerServing: recipeMacrosDTO{
			Kcal:     perServing.Kcal,
			ProteinG: perServing.ProteinG,
			CarbsG:   perServing.CarbsG,
			FatG:     perServing.FatG,
		},
		Ingredients: ingredients,
		CreatedAt:   r.CreatedAt,
		UpdatedAt:   r.UpdatedAt,
	}
}

type saveRecipeRequest struct {
	Name        string  `json:"name"`
	Servings    float64 `json:"servings"`
	Ingredients []struct {
		Name     string  `json:"name"`
		Grams    float64 `json:"grams"`
		Kcal     float64 `json:"kcal"`
		ProteinG float64 `json:"protein_g"`
		CarbsG   float64 `json:"carbs_g"`
		FatG     float64 `json:"fat_g"`
	} `json:"ingredients"`
}

func (req saveRecipeRequest) toInput(userID, recipeID uuid.UUID) nutrition.SaveRecipeInput {
	ingredients := make([]nutrition.RecipeIngredientInput, 0, len(req.Ingredients))
	for _, ing := range req.Ingredients {
		ingredients = append(ingredients, nutrition.RecipeIngredientInput{
			Name:     ing.Name,
			Grams:    ing.Grams,
			Kcal:     ing.Kcal,
			ProteinG: ing.ProteinG,
			CarbsG:   ing.CarbsG,
			FatG:     ing.FatG,
		})
	}
	return nutrition.SaveRecipeInput{
		ID:          recipeID,
		UserID:      userID,
		Name:        req.Name,
		Servings:    req.Servings,
		Ingredients: ingredients,
	}
}

// List handles GET /api/v1/nutrition/recipes.
func (h *RecipesHandler) List(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	recipes, err := h.list.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]recipeDTO, 0, len(recipes))
	for _, rec := range recipes {
		out = append(out, toRecipeDTO(rec))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"recipes": out})
}

// Create handles POST /api/v1/nutrition/recipes.
func (h *RecipesHandler) Create(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req saveRecipeRequest
	if !decode(w, r, &req) {
		return
	}

	created, err := h.create.Execute(r.Context(), req.toInput(userID, uuid.Nil))
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toRecipeDTO(*created))
}

// Get handles GET /api/v1/nutrition/recipes/{id}.
func (h *RecipesHandler) Get(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	recipeID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid recipe id")
		return
	}

	recipe, err := h.get.Execute(r.Context(), userID, recipeID)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toRecipeDTO(*recipe))
}

// Update handles PUT /api/v1/nutrition/recipes/{id}.
func (h *RecipesHandler) Update(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	recipeID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid recipe id")
		return
	}

	var req saveRecipeRequest
	if !decode(w, r, &req) {
		return
	}

	updated, err := h.update.Execute(r.Context(), req.toInput(userID, recipeID))
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toRecipeDTO(*updated))
}

// Delete handles DELETE /api/v1/nutrition/recipes/{id}.
func (h *RecipesHandler) Delete(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	recipeID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid recipe id")
		return
	}

	if err := h.delete.Execute(r.Context(), userID, recipeID); err != nil {
		writeDomainError(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// Log handles POST /api/v1/nutrition/recipes/{id}/log.
func (h *RecipesHandler) Log(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	recipeID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid recipe id")
		return
	}

	var req struct {
		MealType      string  `json:"meal_type"`
		ServingsEaten float64 `json:"servings_eaten"`
		LoggedAt      *string `json:"logged_at"`
	}
	if !decode(w, r, &req) {
		return
	}

	var loggedAt *time.Time
	if req.LoggedAt != nil && strings.TrimSpace(*req.LoggedAt) != "" {
		parsed, err := time.Parse(time.RFC3339, strings.TrimSpace(*req.LoggedAt))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "logged_at must be RFC3339 timestamp")
			return
		}
		loggedAt = &parsed
	}

	entry, err := h.log.Execute(r.Context(), nutrition.LogRecipeInput{
		UserID:        userID,
		RecipeID:      recipeID,
		MealType:      entity.MealType(req.MealType),
		ServingsEaten: req.ServingsEaten,
		LoggedAt:      loggedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toMealLogDTO(entry))
}
