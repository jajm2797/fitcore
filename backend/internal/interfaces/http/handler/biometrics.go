package handler

import (
	"context"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/anthropometry"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type profileUpserter interface {
	Execute(ctx context.Context, in anthropometry.UpsertProfileInput) (*anthropometry.BiometricSummary, error)
}

type summaryGetter interface {
	Execute(ctx context.Context, userID uuid.UUID) (*anthropometry.BiometricSummary, error)
}

type weightLogger interface {
	Execute(ctx context.Context, in anthropometry.LogWeightInput) (*entity.WeightLog, error)
}

type weightLister interface {
	Execute(ctx context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, int, int, error)
}

// BiometricsHandler exposes anthropometric profile, weight logging, and metabolic summary endpoints.
type BiometricsHandler struct {
	upsertProfile profileUpserter
	getSummary    summaryGetter
	logWeight     weightLogger
	listWeights   weightLister
}

// NewBiometricsHandler constructs a BiometricsHandler.
func NewBiometricsHandler(
	upsertProfile profileUpserter,
	getSummary summaryGetter,
	logWeight weightLogger,
	listWeights weightLister,
) *BiometricsHandler {
	return &BiometricsHandler{
		upsertProfile: upsertProfile,
		getSummary:    getSummary,
		logWeight:     logWeight,
		listWeights:   listWeights,
	}
}

type biometricProfileDTO struct {
	ID            string    `json:"id"`
	UserID        string    `json:"user_id"`
	BirthDate     string    `json:"birth_date"`
	BiologicalSex string    `json:"biological_sex"`
	HeightCm      float64   `json:"height_cm"`
	ActivityLevel string    `json:"activity_level"`
	GoalType      string    `json:"goal_type"`
	CreatedAt     time.Time `json:"created_at"`
	UpdatedAt     time.Time `json:"updated_at"`
}

type weightLogDTO struct {
	ID         string    `json:"id"`
	UserID     string    `json:"user_id"`
	WeightKg   float64   `json:"weight_kg"`
	BodyFatPct *float64  `json:"body_fat_pct"`
	WaistCm    *float64  `json:"waist_cm"`
	Notes      *string   `json:"notes"`
	RecordedAt time.Time `json:"recorded_at"`
	CreatedAt  time.Time `json:"created_at"`
}

type macroTargetsDTO struct {
	ProteinGrams int `json:"protein_g"`
	CarbsGrams   int `json:"carbs_g"`
	FatGrams     int `json:"fat_g"`
}

type metabolicMetricsDTO struct {
	AgeYears       int             `json:"age_years"`
	BMI            float64         `json:"bmi"`
	BMICategory    string          `json:"bmi_category"`
	BMR            float64         `json:"bmr"`
	TDEE           float64         `json:"tdee"`
	TargetCalories int             `json:"target_calories"`
	Macros         macroTargetsDTO `json:"macros"`
}

type biometricSummaryDTO struct {
	Profile      biometricProfileDTO  `json:"profile"`
	LatestWeight *weightLogDTO        `json:"latest_weight"`
	Metrics      *metabolicMetricsDTO `json:"metrics"`
}

type weightListDTO struct {
	Items  []weightLogDTO `json:"items"`
	Limit  int            `json:"limit"`
	Offset int            `json:"offset"`
}

func toBiometricProfileDTO(p *entity.UserBiometrics) biometricProfileDTO {
	return biometricProfileDTO{
		ID:            p.ID.String(),
		UserID:        p.UserID.String(),
		BirthDate:     p.BirthDate.UTC().Format("2006-01-02"),
		BiologicalSex: string(p.BiologicalSex),
		HeightCm:      p.HeightCm,
		ActivityLevel: string(p.ActivityLevel),
		GoalType:      string(p.GoalType),
		CreatedAt:     p.CreatedAt,
		UpdatedAt:     p.UpdatedAt,
	}
}

func toWeightLogDTO(w *entity.WeightLog) weightLogDTO {
	return weightLogDTO{
		ID:         w.ID.String(),
		UserID:     w.UserID.String(),
		WeightKg:   w.WeightKg,
		BodyFatPct: w.BodyFatPct,
		WaistCm:    w.WaistCm,
		Notes:      w.Notes,
		RecordedAt: w.RecordedAt,
		CreatedAt:  w.CreatedAt,
	}
}

func toSummaryDTO(s *anthropometry.BiometricSummary) biometricSummaryDTO {
	dto := biometricSummaryDTO{
		Profile: toBiometricProfileDTO(s.Profile),
	}
	if s.LatestWeight != nil {
		wl := toWeightLogDTO(s.LatestWeight)
		dto.LatestWeight = &wl
	}
	if s.Metrics != nil {
		dto.Metrics = &metabolicMetricsDTO{
			AgeYears:       s.Metrics.AgeYears,
			BMI:            s.Metrics.BMI,
			BMICategory:    string(s.Metrics.BMICategory),
			BMR:            s.Metrics.BMR,
			TDEE:           s.Metrics.TDEE,
			TargetCalories: s.Metrics.TargetCalories,
			Macros: macroTargetsDTO{
				ProteinGrams: s.Metrics.Macros.ProteinGrams,
				CarbsGrams:   s.Metrics.Macros.CarbsGrams,
				FatGrams:     s.Metrics.Macros.FatGrams,
			},
		}
	}
	return dto
}

// UpsertProfile handles PUT /api/v1/biometrics/profile.
func (h *BiometricsHandler) UpsertProfile(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		BirthDate       string   `json:"birth_date"`
		BiologicalSex   string   `json:"biological_sex"`
		HeightCm        float64  `json:"height_cm"`
		ActivityLevel   string   `json:"activity_level"`
		GoalType        string   `json:"goal_type"`
		InitialWeightKg *float64 `json:"initial_weight_kg"`
		WeightKg        *float64 `json:"weight_kg"`
		BodyFatPct      *float64 `json:"body_fat_pct"`
		WaistCm         *float64 `json:"waist_cm"`
	}
	if !decode(w, r, &req) {
		return
	}

	birthDate, err := parseBirthDate(req.BirthDate)
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "birth_date must be YYYY-MM-DD")
		return
	}

	weightKg := req.InitialWeightKg
	if weightKg == nil {
		weightKg = req.WeightKg
	}

	summary, err := h.upsertProfile.Execute(r.Context(), anthropometry.UpsertProfileInput{
		UserID:          userID,
		BirthDate:       birthDate,
		BiologicalSex:   entity.BiologicalSex(strings.TrimSpace(req.BiologicalSex)),
		HeightCm:        req.HeightCm,
		ActivityLevel:   entity.ActivityLevel(strings.TrimSpace(req.ActivityLevel)),
		GoalType:        entity.GoalType(strings.TrimSpace(req.GoalType)),
		InitialWeightKg: weightKg,
		BodyFatPct:      req.BodyFatPct,
		WaistCm:         req.WaistCm,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toSummaryDTO(summary))
}

// GetSummary handles GET /api/v1/biometrics/summary.
func (h *BiometricsHandler) GetSummary(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	summary, err := h.getSummary.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toSummaryDTO(summary))
}

// LogWeight handles POST /api/v1/biometrics/weights.
func (h *BiometricsHandler) LogWeight(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		WeightKg   float64  `json:"weight_kg"`
		BodyFatPct *float64 `json:"body_fat_pct"`
		WaistCm    *float64 `json:"waist_cm"`
		Notes      *string  `json:"notes"`
		RecordedAt *string  `json:"recorded_at"`
	}
	if !decode(w, r, &req) {
		return
	}

	var recordedAt *time.Time
	if req.RecordedAt != nil && strings.TrimSpace(*req.RecordedAt) != "" {
		parsed, err := time.Parse(time.RFC3339, strings.TrimSpace(*req.RecordedAt))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "recorded_at must be RFC3339 timestamp")
			return
		}
		recordedAt = &parsed
	}

	entry, err := h.logWeight.Execute(r.Context(), anthropometry.LogWeightInput{
		UserID:     userID,
		WeightKg:   req.WeightKg,
		BodyFatPct: req.BodyFatPct,
		WaistCm:    req.WaistCm,
		Notes:      req.Notes,
		RecordedAt: recordedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toWeightLogDTO(entry))
}

// ListWeights handles GET /api/v1/biometrics/weights.
func (h *BiometricsHandler) ListWeights(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	limit := anthropometry.DefaultWeightListLimit
	if rawLimit := strings.TrimSpace(r.URL.Query().Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil || parsed <= 0 {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "limit must be a positive integer")
			return
		}
		limit = parsed
	}

	offset := 0
	if rawOffset := strings.TrimSpace(r.URL.Query().Get("offset")); rawOffset != "" {
		parsed, err := strconv.Atoi(rawOffset)
		if err != nil || parsed < 0 {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "offset must be a non-negative integer")
			return
		}
		offset = parsed
	}

	items, normLimit, normOffset, err := h.listWeights.Execute(r.Context(), userID, limit, offset)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]weightLogDTO, 0, len(items))
	for i := range items {
		out = append(out, toWeightLogDTO(&items[i]))
	}
	httpx.WriteJSON(w, http.StatusOK, weightListDTO{
		Items:  out,
		Limit:  normLimit,
		Offset: normOffset,
	})
}

func parseBirthDate(raw string) (time.Time, error) {
	trimmed := strings.TrimSpace(raw)
	if t, err := time.Parse("2006-01-02", trimmed); err == nil {
		return t.UTC(), nil
	}
	t, err := time.Parse(time.RFC3339, trimmed)
	if err != nil {
		return time.Time{}, err
	}
	return time.Date(t.UTC().Year(), t.UTC().Month(), t.UTC().Day(), 0, 0, 0, 0, time.UTC), nil
}
