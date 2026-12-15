package handler

import (
	"context"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/training"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type exerciseSearcher interface {
	Execute(ctx context.Context, userID uuid.UUID, muscleGroup *entity.MuscleGroup, query string, limit int) ([]entity.Exercise, error)
}

type exerciseCreator interface {
	Execute(ctx context.Context, in training.CreateExerciseInput) (*entity.Exercise, error)
}

type weeklyRoutinesLister interface {
	Execute(ctx context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error)
}

type routineDayUpserter interface {
	Execute(ctx context.Context, in training.UpsertRoutineDayInput) (*entity.WeeklyRoutine, error)
}

type workoutSessionStarter interface {
	Execute(ctx context.Context, in training.StartWorkoutSessionInput) (*entity.WorkoutSession, error)
}

type workoutSetLogger interface {
	Execute(ctx context.Context, in training.LogWorkoutSetInput) (*entity.WorkoutSet, error)
}

type workoutSessionFinisher interface {
	Execute(ctx context.Context, userID, sessionID uuid.UUID, notes *string) (*entity.WorkoutSession, error)
}

type exerciseHistoryGetter interface {
	Execute(ctx context.Context, userID, exerciseID uuid.UUID, limit int) ([]entity.WorkoutSet, error)
}

type spinningSessionLogger interface {
	Execute(ctx context.Context, in training.LogSpinningSessionInput) (*entity.SpinningSession, error)
}

type dailySpinningGetter interface {
	Execute(ctx context.Context, userID uuid.UUID, localDate time.Time, loc *time.Location) (*entity.DailySpinningSummary, error)
}

// TrainingHandler exposes exercise catalog, weekly routines, live workout, and spinning endpoints.
type TrainingHandler struct {
	searchExercises exerciseSearcher
	createExercise  exerciseCreator
	listRoutines    weeklyRoutinesLister
	upsertRoutine   routineDayUpserter
	startSession    workoutSessionStarter
	logSet          workoutSetLogger
	finishSession   workoutSessionFinisher
	getHistory      exerciseHistoryGetter
	logSpinning     spinningSessionLogger
	getDailySpin    dailySpinningGetter
}

// NewTrainingHandler constructs a TrainingHandler.
func NewTrainingHandler(
	searchExercises exerciseSearcher,
	createExercise exerciseCreator,
	listRoutines weeklyRoutinesLister,
	upsertRoutine routineDayUpserter,
	startSession workoutSessionStarter,
	logSet workoutSetLogger,
	finishSession workoutSessionFinisher,
	getHistory exerciseHistoryGetter,
	logSpinning spinningSessionLogger,
	getDailySpin dailySpinningGetter,
) *TrainingHandler {
	return &TrainingHandler{
		searchExercises: searchExercises,
		createExercise:  createExercise,
		listRoutines:    listRoutines,
		upsertRoutine:   upsertRoutine,
		startSession:    startSession,
		logSet:          logSet,
		finishSession:   finishSession,
		getHistory:      getHistory,
		logSpinning:     logSpinning,
		getDailySpin:    getDailySpin,
	}
}

type exerciseDTO struct {
	ID           string    `json:"id"`
	UserID       *string   `json:"user_id,omitempty"`
	Name         string    `json:"name"`
	MuscleGroup  string    `json:"muscle_group"`
	Instructions *string   `json:"instructions,omitempty"`
	VisualCue    *string   `json:"visual_cue,omitempty"`
	CreatedAt    time.Time `json:"created_at"`
}

func toExerciseDTO(e entity.Exercise) exerciseDTO {
	var uid *string
	if e.UserID != nil {
		s := e.UserID.String()
		uid = &s
	}
	return exerciseDTO{
		ID:           e.ID.String(),
		UserID:       uid,
		Name:         e.Name,
		MuscleGroup:  string(e.MuscleGroup),
		Instructions: e.Instructions,
		VisualCue:    e.VisualCue,
		CreatedAt:    e.CreatedAt,
	}
}

type routineExerciseDTO struct {
	ID          string       `json:"id"`
	ExerciseID  string       `json:"exercise_id"`
	Exercise    *exerciseDTO `json:"exercise,omitempty"`
	SortOrder   int          `json:"sort_order"`
	TargetSets  int          `json:"target_sets"`
	TargetReps  string       `json:"target_reps"`
	RestSeconds int          `json:"rest_seconds"`
}

type weeklyRoutineDTO struct {
	ID                   string               `json:"id"`
	UserID               string               `json:"user_id"`
	Weekday              int                  `json:"weekday"`
	Title                string               `json:"title"`
	IncludeDailySpinning bool                 `json:"include_daily_spinning"`
	UpdatedAt            time.Time            `json:"updated_at"`
	Exercises            []routineExerciseDTO `json:"exercises"`
}

func toWeeklyRoutineDTO(r entity.WeeklyRoutine) weeklyRoutineDTO {
	items := make([]routineExerciseDTO, 0, len(r.Exercises))
	for _, ex := range r.Exercises {
		var exDTO *exerciseDTO
		if ex.Exercise != nil {
			d := toExerciseDTO(*ex.Exercise)
			exDTO = &d
		}
		items = append(items, routineExerciseDTO{
			ID:          ex.ID.String(),
			ExerciseID:  ex.ExerciseID.String(),
			Exercise:    exDTO,
			SortOrder:   ex.SortOrder,
			TargetSets:  ex.TargetSets,
			TargetReps:  ex.TargetReps,
			RestSeconds: ex.RestSeconds,
		})
	}
	return weeklyRoutineDTO{
		ID:                   r.ID.String(),
		UserID:               r.UserID.String(),
		Weekday:              r.Weekday,
		Title:                r.Title,
		IncludeDailySpinning: r.IncludeDailySpinning,
		UpdatedAt:            r.UpdatedAt,
		Exercises:            items,
	}
}

type workoutSetDTO struct {
	ID          string    `json:"id"`
	SessionID   string    `json:"session_id"`
	ExerciseID  string    `json:"exercise_id"`
	SetNumber   int       `json:"set_number"`
	Reps        int       `json:"reps"`
	WeightValue float64   `json:"weight_value"`
	WeightUnit  string    `json:"weight_unit"`
	RPE         *float64  `json:"rpe,omitempty"`
	RestSeconds *int      `json:"rest_seconds,omitempty"`
	LoggedAt    time.Time `json:"logged_at"`
}

func toWorkoutSetDTO(s entity.WorkoutSet) workoutSetDTO {
	return workoutSetDTO{
		ID:          s.ID.String(),
		SessionID:   s.SessionID.String(),
		ExerciseID:  s.ExerciseID.String(),
		SetNumber:   s.SetNumber,
		Reps:        s.Reps,
		WeightValue: s.WeightValue,
		WeightUnit:  string(s.WeightUnit),
		RPE:         s.RPE,
		RestSeconds: s.RestSeconds,
		LoggedAt:    s.LoggedAt,
	}
}

type workoutSessionDTO struct {
	ID         string          `json:"id"`
	UserID     string          `json:"user_id"`
	RoutineID  *string         `json:"routine_id,omitempty"`
	Title      string          `json:"title"`
	StartedAt  time.Time       `json:"started_at"`
	FinishedAt *time.Time      `json:"finished_at,omitempty"`
	Notes      *string         `json:"notes,omitempty"`
	Sets       []workoutSetDTO `json:"sets"`
}

func toWorkoutSessionDTO(s *entity.WorkoutSession) workoutSessionDTO {
	var rid *string
	if s.RoutineID != nil {
		v := s.RoutineID.String()
		rid = &v
	}
	sets := make([]workoutSetDTO, 0, len(s.Sets))
	for _, st := range s.Sets {
		sets = append(sets, toWorkoutSetDTO(st))
	}
	return workoutSessionDTO{
		ID:         s.ID.String(),
		UserID:     s.UserID.String(),
		RoutineID:  rid,
		Title:      s.Title,
		StartedAt:  s.StartedAt,
		FinishedAt: s.FinishedAt,
		Notes:      s.Notes,
		Sets:       sets,
	}
}

type spinningSessionDTO struct {
	ID              string    `json:"id"`
	UserID          string    `json:"user_id"`
	DurationMinutes int       `json:"duration_minutes"`
	ResistanceLevel int       `json:"resistance_level"`
	AvgHeartRate    *int      `json:"avg_heart_rate,omitempty"`
	CaloriesBurned  float64   `json:"calories_burned"`
	Notes           *string   `json:"notes,omitempty"`
	PerformedAt     time.Time `json:"performed_at"`
}

func toSpinningSessionDTO(s *entity.SpinningSession) spinningSessionDTO {
	return spinningSessionDTO{
		ID:              s.ID.String(),
		UserID:          s.UserID.String(),
		DurationMinutes: s.DurationMinutes,
		ResistanceLevel: s.ResistanceLevel,
		AvgHeartRate:    s.AvgHeartRate,
		CaloriesBurned:  s.CaloriesBurned,
		Notes:           s.Notes,
		PerformedAt:     s.PerformedAt,
	}
}

// SearchExercises handles GET /api/v1/exercises?muscle_group=<group>&q=<query>.
func (h *TrainingHandler) SearchExercises(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var mg *entity.MuscleGroup
	if raw := strings.TrimSpace(r.URL.Query().Get("muscle_group")); raw != "" {
		g := entity.MuscleGroup(raw)
		mg = &g
	}

	limit := 50
	if rawLimit := strings.TrimSpace(r.URL.Query().Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "limit must be an integer")
			return
		}
		limit = parsed
	}

	items, err := h.searchExercises.Execute(r.Context(), userID, mg, r.URL.Query().Get("q"), limit)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]exerciseDTO, 0, len(items))
	for _, ex := range items {
		out = append(out, toExerciseDTO(ex))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"exercises": out})
}

// CreateExercise handles POST /api/v1/exercises.
func (h *TrainingHandler) CreateExercise(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		Name         string  `json:"name"`
		MuscleGroup  string  `json:"muscle_group"`
		Instructions *string `json:"instructions"`
		VisualCue    *string `json:"visual_cue"`
	}
	if !decode(w, r, &req) {
		return
	}

	ex, err := h.createExercise.Execute(r.Context(), training.CreateExerciseInput{
		UserID:       userID,
		Name:         req.Name,
		MuscleGroup:  entity.MuscleGroup(strings.TrimSpace(req.MuscleGroup)),
		Instructions: req.Instructions,
		VisualCue:    req.VisualCue,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toExerciseDTO(*ex))
}

// ListRoutines handles GET /api/v1/routines.
func (h *TrainingHandler) ListRoutines(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	routines, err := h.listRoutines.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]weeklyRoutineDTO, 0, len(routines))
	for _, rt := range routines {
		out = append(out, toWeeklyRoutineDTO(rt))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"routines": out})
}

// UpsertRoutineDay handles PUT /api/v1/routines/{weekday}.
func (h *TrainingHandler) UpsertRoutineDay(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	weekday, err := strconv.Atoi(strings.TrimSpace(chi.URLParam(r, "weekday")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "weekday must be an integer between 1 and 7")
		return
	}

	var req struct {
		Title                string `json:"title"`
		IncludeDailySpinning bool   `json:"include_daily_spinning"`
		Exercises            []struct {
			ExerciseID  string `json:"exercise_id"`
			SortOrder   int    `json:"sort_order"`
			TargetSets  int    `json:"target_sets"`
			TargetReps  string `json:"target_reps"`
			RestSeconds int    `json:"rest_seconds"`
		} `json:"exercises"`
	}
	if !decode(w, r, &req) {
		return
	}

	slots := make([]training.RoutineExerciseSlotInput, 0, len(req.Exercises))
	for _, item := range req.Exercises {
		exID, err := uuid.Parse(strings.TrimSpace(item.ExerciseID))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid exercise_id")
			return
		}
		slots = append(slots, training.RoutineExerciseSlotInput{
			ExerciseID:  exID,
			SortOrder:   item.SortOrder,
			TargetSets:  item.TargetSets,
			TargetReps:  item.TargetReps,
			RestSeconds: item.RestSeconds,
		})
	}

	routine, err := h.upsertRoutine.Execute(r.Context(), training.UpsertRoutineDayInput{
		UserID:               userID,
		Weekday:              weekday,
		Title:                req.Title,
		IncludeDailySpinning: req.IncludeDailySpinning,
		Exercises:            slots,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toWeeklyRoutineDTO(*routine))
}

// StartWorkoutSession handles POST /api/v1/workouts/sessions.
func (h *TrainingHandler) StartWorkoutSession(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		RoutineID *string `json:"routine_id"`
		Title     string  `json:"title"`
		Notes     *string `json:"notes"`
	}
	if !decode(w, r, &req) {
		return
	}

	var routineID *uuid.UUID
	if req.RoutineID != nil && strings.TrimSpace(*req.RoutineID) != "" {
		parsed, err := uuid.Parse(strings.TrimSpace(*req.RoutineID))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid routine_id")
			return
		}
		routineID = &parsed
	}

	session, err := h.startSession.Execute(r.Context(), training.StartWorkoutSessionInput{
		UserID:    userID,
		RoutineID: routineID,
		Title:     req.Title,
		Notes:     req.Notes,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toWorkoutSessionDTO(session))
}

// LogWorkoutSet handles POST /api/v1/workouts/sessions/{id}/sets.
func (h *TrainingHandler) LogWorkoutSet(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	sessionID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid session id")
		return
	}

	var req struct {
		ExerciseID  string   `json:"exercise_id"`
		SetNumber   int      `json:"set_number"`
		Reps        int      `json:"reps"`
		WeightValue float64  `json:"weight_value"`
		WeightUnit  string   `json:"weight_unit"`
		RPE         *float64 `json:"rpe"`
		RestSeconds *int     `json:"rest_seconds"`
	}
	if !decode(w, r, &req) {
		return
	}

	exerciseID, err := uuid.Parse(strings.TrimSpace(req.ExerciseID))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid exercise_id")
		return
	}

	set, err := h.logSet.Execute(r.Context(), training.LogWorkoutSetInput{
		UserID:      userID,
		SessionID:   sessionID,
		ExerciseID:  exerciseID,
		SetNumber:   req.SetNumber,
		Reps:        req.Reps,
		WeightValue: req.WeightValue,
		WeightUnit:  entity.WeightUnit(strings.TrimSpace(req.WeightUnit)),
		RPE:         req.RPE,
		RestSeconds: req.RestSeconds,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toWorkoutSetDTO(*set))
}

// FinishWorkoutSession handles POST /api/v1/workouts/sessions/{id}/finish.
func (h *TrainingHandler) FinishWorkoutSession(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	sessionID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid session id")
		return
	}

	var req struct {
		Notes *string `json:"notes"`
	}
	if r.ContentLength > 0 {
		if !decode(w, r, &req) {
			return
		}
	}

	session, err := h.finishSession.Execute(r.Context(), userID, sessionID, req.Notes)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toWorkoutSessionDTO(session))
}

// GetExerciseHistory handles GET /api/v1/exercises/{id}/history?limit=10.
func (h *TrainingHandler) GetExerciseHistory(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	exerciseID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid exercise id")
		return
	}

	limit := 10
	if rawLimit := strings.TrimSpace(r.URL.Query().Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "limit must be an integer")
			return
		}
		limit = parsed
	}

	sets, err := h.getHistory.Execute(r.Context(), userID, exerciseID, limit)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	out := make([]workoutSetDTO, 0, len(sets))
	for _, s := range sets {
		out = append(out, toWorkoutSetDTO(s))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"sets": out})
}

// LogSpinning handles POST /api/v1/cardio/spinning.
func (h *TrainingHandler) LogSpinning(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		DurationMinutes int     `json:"duration_minutes"`
		ResistanceLevel int     `json:"resistance_level"`
		AvgHeartRate    *int    `json:"avg_heart_rate"`
		Notes           *string `json:"notes"`
		PerformedAt     *string `json:"performed_at"`
	}
	if !decode(w, r, &req) {
		return
	}

	var performedAt *time.Time
	if req.PerformedAt != nil && strings.TrimSpace(*req.PerformedAt) != "" {
		parsed, err := time.Parse(time.RFC3339, strings.TrimSpace(*req.PerformedAt))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "performed_at must be RFC3339 timestamp")
			return
		}
		performedAt = &parsed
	}

	session, err := h.logSpinning.Execute(r.Context(), training.LogSpinningSessionInput{
		UserID:          userID,
		DurationMinutes: req.DurationMinutes,
		ResistanceLevel: req.ResistanceLevel,
		AvgHeartRate:    req.AvgHeartRate,
		Notes:           req.Notes,
		PerformedAt:     performedAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, toSpinningSessionDTO(session))
}

// GetDailySpinning handles GET /api/v1/cardio/spinning/daily?date=YYYY-MM-DD&tz=IANA_TZ.
func (h *TrainingHandler) GetDailySpinning(w http.ResponseWriter, r *http.Request) {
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

	summary, err := h.getDailySpin.Execute(r.Context(), userID, localDate, loc)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	sessions := make([]spinningSessionDTO, 0, len(summary.Sessions))
	for i := range summary.Sessions {
		sessions = append(sessions, toSpinningSessionDTO(&summary.Sessions[i]))
	}

	httpx.WriteJSON(w, http.StatusOK, map[string]any{
		"date":                   summary.Date,
		"total_calories_burned":  summary.TotalCaloriesBurned,
		"total_duration_minutes": summary.TotalDurationMinutes,
		"sessions":               sessions,
	})
}
