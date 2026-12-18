package handler

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/nutrition"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

const maxPhotoUploadBytes = 5 << 20 // 5 MB

type mealLogger interface {
	Execute(ctx context.Context, in nutrition.LogMealInput) (*entity.MealLog, error)
}

type mealDeleter interface {
	Execute(ctx context.Context, userID, mealID uuid.UUID) error
}

type mealPhotoEstimator interface {
	Execute(ctx context.Context, mimeType string, imageBytes []byte, hint string) (*entity.MealEstimate, error)
}

type hydrationLogger interface {
	Execute(ctx context.Context, in nutrition.LogHydrationInput) (*entity.HydrationLog, error)
}

type dailyIntakeGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, localDate time.Time, loc *time.Location) (*entity.DailyIntakeSummary, error)
}

type mealsCopier interface {
	Execute(ctx context.Context, in nutrition.CopyMealsInput) ([]entity.MealLog, error)
}

// NutritionHandler exposes meal logging, AI photo estimation, daily summary, and hydration endpoints.
type NutritionHandler struct {
	logMeal       mealLogger
	deleteMeal    mealDeleter
	estimatePhoto mealPhotoEstimator
	logHydration  hydrationLogger
	getDaily      dailyIntakeGetter
	copyMeals     mealsCopier
}

// WithCopyMeals attaches the CopyMealsUseCase to NutritionHandler.
func (h *NutritionHandler) WithCopyMeals(copier mealsCopier) *NutritionHandler {
	h.copyMeals = copier
	return h
}

// NewNutritionHandler constructs a NutritionHandler.
func NewNutritionHandler(
	logMeal mealLogger,
	deleteMeal mealDeleter,
	estimatePhoto mealPhotoEstimator,
	logHydration hydrationLogger,
	getDaily dailyIntakeGetter,
) *NutritionHandler {
	return &NutritionHandler{
		logMeal:       logMeal,
		deleteMeal:    deleteMeal,
		estimatePhoto: estimatePhoto,
		logHydration:  logHydration,
		getDaily:      getDaily,
	}
}

type mealLogDTO struct {
	ID        string    `json:"id"`
	UserID    string    `json:"user_id"`
	MealType  string    `json:"meal_type"`
	Name      string    `json:"name"`
	Source    string    `json:"source"`
	Calories  float64   `json:"calories"`
	ProteinG  float64   `json:"protein_g"`
	CarbsG    float64   `json:"carbs_g"`
	FatsG     float64   `json:"fats_g"`
	Notes     *string   `json:"notes"`
	LoggedAt  time.Time `json:"logged_at"`
	CreatedAt time.Time `json:"created_at"`
}

type hydrationLogDTO struct {
	ID        string    `json:"id"`
	UserID    string    `json:"user_id"`
	AmountMl  int       `json:"amount_ml"`
	LoggedAt  time.Time `json:"logged_at"`
	CreatedAt time.Time `json:"created_at"`
}

type mealEstimateDTO struct {
	Name       string  `json:"name"`
	Calories   float64 `json:"calories"`
	ProteinG   float64 `json:"protein_g"`
	CarbsG     float64 `json:"carbs_g"`
	FatsG      float64 `json:"fats_g"`
	Confidence string  `json:"confidence"`
	Notes      string  `json:"notes"`
}

type dailyIntakeSummaryDTO struct {
	Date              string            `json:"date"`
	TotalCalories     float64           `json:"total_calories"`
	TotalProteinG     float64           `json:"total_protein_g"`
	TotalCarbsG       float64           `json:"total_carbs_g"`
	TotalFatsG        float64           `json:"total_fats_g"`
	Meals             []mealLogDTO      `json:"meals"`
	CaloriesBurned    float64           `json:"calories_burned"`
	Activities        []activityLogDTO  `json:"activities"`
	HydrationTotalMl  int               `json:"hydration_total_ml"`
	HydrationTargetMl int               `json:"hydration_target_ml"`
	HydrationLogs     []hydrationLogDTO `json:"hydration_logs"`
}

func toMealLogDTO(m *entity.MealLog) mealLogDTO {
	return mealLogDTO{
		ID:        m.ID.String(),
		UserID:    m.UserID.String(),
		MealType:  string(m.MealType),
		Name:      m.Name,
		Source:    string(m.Source),
		Calories:  m.Calories,
		ProteinG:  m.ProteinG,
		CarbsG:    m.CarbsG,
		FatsG:     m.FatsG,
		Notes:     m.Notes,
		LoggedAt:  m.LoggedAt,
		CreatedAt: m.CreatedAt,
	}
}

func toHydrationLogDTO(h *entity.HydrationLog) hydrationLogDTO {
	return hydrationLogDTO{
		ID:        h.ID.String(),
		UserID:    h.UserID.String(),
		AmountMl:  h.AmountMl,
		LoggedAt:  h.LoggedAt,
		CreatedAt: h.CreatedAt,
	}
}

// LogMeal handles POST /api/v1/nutrition/meals.
func (h *NutritionHandler) LogMeal(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		MealType string  `json:"meal_type"`
		Name     string  `json:"name"`
		Source   string  `json:"source"`
		Calories float64 `json:"calories"`
		ProteinG float64 `json:"protein_g"`
		CarbsG   float64 `json:"carbs_g"`
		FatsG    float64 `json:"fats_g"`
		Notes    *string `json:"notes"`
		LoggedAt *string `json:"logged_at"`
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

	source := entity.MealSource(strings.TrimSpace(req.Source))
	if source == "" {
		source = entity.MealSourceManual
	}

	entry, err := h.logMeal.Execute(r.Context(), nutrition.LogMealInput{
		UserID:   userID,
		MealType: entity.MealType(strings.TrimSpace(req.MealType)),
		Name:     req.Name,
		Source:   source,
		Calories: req.Calories,
		ProteinG: req.ProteinG,
		CarbsG:   req.CarbsG,
		FatsG:    req.FatsG,
		Notes:    req.Notes,
		LoggedAt: loggedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toMealLogDTO(entry))
}

// GetDaily handles GET /api/v1/nutrition/daily?date=YYYY-MM-DD&tz=IANA_TZ.
func (h *NutritionHandler) GetDaily(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	localDate, loc, err := parseLocalDateAndTZ(r)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	summary, err := h.getDaily.Execute(r.Context(), userID, localDate, loc)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	mealsOut := make([]mealLogDTO, 0, len(summary.Meals))
	for i := range summary.Meals {
		mealsOut = append(mealsOut, toMealLogDTO(&summary.Meals[i]))
	}
	activitiesOut := make([]activityLogDTO, 0, len(summary.Activities))
	for i := range summary.Activities {
		activitiesOut = append(activitiesOut, toActivityLogDTO(&summary.Activities[i]))
	}
	hydrationOut := make([]hydrationLogDTO, 0, len(summary.HydrationLogs))
	for i := range summary.HydrationLogs {
		hydrationOut = append(hydrationOut, toHydrationLogDTO(&summary.HydrationLogs[i]))
	}

	httpx.WriteJSON(w, http.StatusOK, dailyIntakeSummaryDTO{
		Date:              summary.Date,
		TotalCalories:     summary.TotalCalories,
		TotalProteinG:     summary.TotalProteinG,
		TotalCarbsG:       summary.TotalCarbsG,
		TotalFatsG:        summary.TotalFatsG,
		Meals:             mealsOut,
		CaloriesBurned:    summary.CaloriesBurned,
		Activities:        activitiesOut,
		HydrationTotalMl:  summary.HydrationTotalMl,
		HydrationTargetMl: summary.HydrationTargetMl,
		HydrationLogs:     hydrationOut,
	})
}

// DeleteMeal handles DELETE /api/v1/nutrition/meals/{id}.
func (h *NutritionHandler) DeleteMeal(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	mealID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid meal id")
		return
	}

	if err := h.deleteMeal.Execute(r.Context(), userID, mealID); err != nil {
		writeDomainError(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// EstimatePhoto handles POST /api/v1/nutrition/estimate-photo.
func (h *NutritionHandler) EstimatePhoto(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	start := time.Now()
	reqID := chimw.GetReqID(r.Context())

	// Allow small overhead for multipart boundaries and hint field above the 5 MB image cap.
	r.Body = http.MaxBytesReader(w, r.Body, maxPhotoUploadBytes+64*1024)
	if err := r.ParseMultipartForm(maxPhotoUploadBytes); err != nil {
		var maxErr *http.MaxBytesError
		if errors.As(err, &maxErr) {
			httpx.WriteError(w, http.StatusRequestEntityTooLarge, "payload_too_large", "image must be 5 MB or smaller")
			return
		}
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid multipart form")
		return
	}
	if r.MultipartForm != nil {
		defer func() { _ = r.MultipartForm.RemoveAll() }()
	}

	file, _, err := r.FormFile("image")
	if err != nil {
		file, _, err = r.FormFile("file")
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "image file is required")
			return
		}
	}
	defer func() { _ = file.Close() }()

	imageBytes, err := io.ReadAll(io.LimitReader(file, maxPhotoUploadBytes+1))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "failed to read image file")
		return
	}
	if len(imageBytes) == 0 {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "image file is empty")
		return
	}
	if len(imageBytes) > maxPhotoUploadBytes {
		httpx.WriteError(w, http.StatusRequestEntityTooLarge, "payload_too_large", "image must be 5 MB or smaller")
		return
	}

	detectedMIME := http.DetectContentType(imageBytes)
	if !isAllowedImageMIME(detectedMIME) {
		httpx.WriteError(w, http.StatusUnsupportedMediaType, "unsupported_media_type", "only JPEG, PNG, and WebP images are supported")
		return
	}

	hint := r.FormValue("hint")
	hintRunes := utf8.RuneCountInString(strings.TrimSpace(hint))
	est, err := h.estimatePhoto.Execute(r.Context(), detectedMIME, imageBytes, hint)
	if err != nil {
		slog.Error("estimate-photo request failed",
			"request_id", reqID,
			"user_id", userID.String(),
			"mime_type", detectedMIME,
			"image_bytes_len", len(imageBytes),
			"hint_rune_count", hintRunes,
			"duration_ms", time.Since(start).Milliseconds(),
			"stage", "estimate_photo",
			"err", err,
		)
		writeDomainError(w, err)
		return
	}

	slog.Info("estimate-photo request succeeded",
		"request_id", reqID,
		"user_id", userID.String(),
		"mime_type", detectedMIME,
		"image_bytes_len", len(imageBytes),
		"hint_rune_count", hintRunes,
		"duration_ms", time.Since(start).Milliseconds(),
		"stage", "estimate_photo_success",
	)

	httpx.WriteJSON(w, http.StatusOK, mealEstimateDTO{
		Name:       est.Name,
		Calories:   est.Calories,
		ProteinG:   est.ProteinG,
		CarbsG:     est.CarbsG,
		FatsG:      est.FatsG,
		Confidence: est.Confidence,
		Notes:      est.Notes,
	})
}

// LogHydration handles POST /api/v1/hydration/logs.
func (h *NutritionHandler) LogHydration(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		AmountMl int     `json:"amount_ml"`
		LoggedAt *string `json:"logged_at"`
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

	entry, err := h.logHydration.Execute(r.Context(), nutrition.LogHydrationInput{
		UserID:   userID,
		AmountMl: req.AmountMl,
		LoggedAt: loggedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toHydrationLogDTO(entry))
}

// CopyMeals handles POST /api/v1/nutrition/meals/copy.
func (h *NutritionHandler) CopyMeals(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}
	if h.copyMeals == nil {
		httpx.WriteError(w, http.StatusNotImplemented, "not_implemented", "meal copying is not configured")
		return
	}

	var req struct {
		SourceDate string          `json:"source_date"`
		TargetDate string          `json:"target_date"`
		TZOffset   json.RawMessage `json:"tz_offset"`
		TZ         string          `json:"tz"`
		MealType   *string         `json:"meal_type"`
	}
	if !decode(w, r, &req) {
		return
	}

	loc, err := resolveBodyLocation(req.TZ, req.TZOffset)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", err.Error())
		return
	}

	sourceDate, err := time.ParseInLocation("2006-01-02", strings.TrimSpace(req.SourceDate), loc)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "source_date must be YYYY-MM-DD")
		return
	}
	targetDate, err := time.ParseInLocation("2006-01-02", strings.TrimSpace(req.TargetDate), loc)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "target_date must be YYYY-MM-DD")
		return
	}

	var mealType *entity.MealType
	if req.MealType != nil && strings.TrimSpace(*req.MealType) != "" {
		mt := entity.MealType(strings.TrimSpace(*req.MealType))
		mealType = &mt
	}

	copied, err := h.copyMeals.Execute(r.Context(), nutrition.CopyMealsInput{
		UserID:     userID,
		SourceDate: sourceDate,
		TargetDate: targetDate,
		Loc:        loc,
		MealType:   mealType,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]mealLogDTO, 0, len(copied))
	for i := range copied {
		out = append(out, toMealLogDTO(&copied[i]))
	}
	httpx.WriteJSON(w, http.StatusCreated, map[string]any{
		"copied_count": len(out),
		"meals":        out,
	})
}

func resolveBodyLocation(rawTZ string, rawOffset json.RawMessage) (*time.Location, error) {
	trimmedTZ := strings.TrimSpace(rawTZ)
	if trimmedTZ != "" {
		if strings.EqualFold(trimmedTZ, "local") {
			return nil, errors.New("invalid timezone")
		}
		loc, err := time.LoadLocation(trimmedTZ)
		if err != nil {
			return nil, errors.New("invalid timezone")
		}
		return loc, nil
	}

	trimmedOffset := strings.TrimSpace(string(rawOffset))
	if trimmedOffset == "" || trimmedOffset == "null" {
		return time.UTC, nil
	}

	// Support integer minutes (e.g. -240)
	if minutes, err := strconv.Atoi(trimmedOffset); err == nil {
		if minutes < -720 || minutes > 840 {
			return nil, errors.New("tz_offset must be between -720 and 840 minutes")
		}
		return time.FixedZone(fmt.Sprintf("UTC%+d", minutes/60), minutes*60), nil
	}

	// Support JSON string (e.g. "-04:00" or "-240")
	var strOffset string
	if err := json.Unmarshal(rawOffset, &strOffset); err == nil {
		strOffset = strings.TrimSpace(strOffset)
		if strOffset == "" {
			return time.UTC, nil
		}
		if minutes, err := strconv.Atoi(strOffset); err == nil {
			if minutes < -720 || minutes > 840 {
				return nil, errors.New("tz_offset must be between -720 and 840 minutes")
			}
			return time.FixedZone(fmt.Sprintf("UTC%+d", minutes/60), minutes*60), nil
		}
		if t, err := time.Parse("-07:00", strOffset); err == nil {
			_, offsetSec := t.Zone()
			return time.FixedZone(strOffset, offsetSec), nil
		}
	}

	return nil, errors.New("invalid tz_offset")
}

func isAllowedImageMIME(mimeType string) bool {
	switch mimeType {
	case "image/jpeg", "image/png", "image/webp":
		return true
	default:
		return false
	}
}
