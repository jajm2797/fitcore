package http_test

import (
	"bytes"
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/google/uuid"

	apptraining "github.com/jajm2797/fitcore/backend/internal/application/training"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type httpExerciseRepo struct {
	items map[uuid.UUID]entity.Exercise
}

func newHTTPExerciseRepo() *httpExerciseRepo {
	id := uuid.MustParse("01931000-0000-7000-8000-000000000001")
	return &httpExerciseRepo{
		items: map[uuid.UUID]entity.Exercise{
			id: {ID: id, Name: "Press de banca plano", MuscleGroup: entity.MuscleGroupChest},
		},
	}
}

func (r *httpExerciseRepo) Search(_ context.Context, userID uuid.UUID, mg *entity.MuscleGroup, _ string, limit int) ([]entity.Exercise, error) {
	var out []entity.Exercise
	for _, e := range r.items {
		if e.UserID != nil && *e.UserID != userID {
			continue
		}
		if mg != nil && e.MuscleGroup != *mg {
			continue
		}
		out = append(out, e)
		if len(out) >= limit {
			break
		}
	}
	return out, nil
}

func (r *httpExerciseRepo) Create(_ context.Context, ex *entity.Exercise) error {
	id, _ := uuid.NewV7()
	ex.ID = id
	ex.CreatedAt = time.Now().UTC()
	r.items[id] = *ex
	return nil
}

func (r *httpExerciseRepo) FindAccessibleByIDs(_ context.Context, userID uuid.UUID, ids []uuid.UUID) (map[uuid.UUID]entity.Exercise, error) {
	out := make(map[uuid.UUID]entity.Exercise)
	for _, id := range ids {
		if e, ok := r.items[id]; ok && (e.UserID == nil || *e.UserID == userID) {
			out[id] = e
		}
	}
	return out, nil
}

type httpRoutineRepo struct {
	byUser map[uuid.UUID]map[int]entity.WeeklyRoutine
}

func (r *httpRoutineRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error) {
	var out []entity.WeeklyRoutine
	for _, rt := range r.byUser[userID] {
		out = append(out, rt)
	}
	return out, nil
}

func (r *httpRoutineRepo) FindByUserAndWeekday(_ context.Context, userID uuid.UUID, weekday int) (*entity.WeeklyRoutine, error) {
	if rt, ok := r.byUser[userID][weekday]; ok {
		return &rt, nil
	}
	return nil, domain.ErrRoutineNotFound
}

func (r *httpRoutineRepo) ReplaceDay(_ context.Context, routine *entity.WeeklyRoutine) error {
	if r.byUser == nil {
		r.byUser = make(map[uuid.UUID]map[int]entity.WeeklyRoutine)
	}
	if r.byUser[routine.UserID] == nil {
		r.byUser[routine.UserID] = make(map[int]entity.WeeklyRoutine)
	}
	id, _ := uuid.NewV7()
	routine.ID = id
	r.byUser[routine.UserID][routine.Weekday] = *routine
	return nil
}

type httpWorkoutRepo struct {
	sessions map[uuid.UUID]entity.WorkoutSession
	sets     []entity.WorkoutSet
}

func (r *httpWorkoutRepo) CreateSession(_ context.Context, s *entity.WorkoutSession) error {
	if r.sessions == nil {
		r.sessions = make(map[uuid.UUID]entity.WorkoutSession)
	}
	id, _ := uuid.NewV7()
	s.ID = id
	r.sessions[id] = *s
	return nil
}

func (r *httpWorkoutRepo) FindSessionByIDAndUser(_ context.Context, sessionID, userID uuid.UUID) (*entity.WorkoutSession, error) {
	s, ok := r.sessions[sessionID]
	if !ok || s.UserID != userID {
		return nil, domain.ErrWorkoutSessionNotFound
	}
	return &s, nil
}

func (r *httpWorkoutRepo) AddSet(_ context.Context, userID uuid.UUID, set *entity.WorkoutSet) error {
	s, ok := r.sessions[set.SessionID]
	if !ok || s.UserID != userID {
		return domain.ErrWorkoutSessionNotFound
	}
	if s.FinishedAt != nil {
		return domain.ErrWorkoutSessionFinished
	}
	id, _ := uuid.NewV7()
	set.ID = id
	r.sets = append(r.sets, *set)
	return nil
}

func (r *httpWorkoutRepo) FinishSession(_ context.Context, sessionID, userID uuid.UUID, finishedAt time.Time, notes *string) (*entity.WorkoutSession, error) {
	s, ok := r.sessions[sessionID]
	if !ok || s.UserID != userID {
		return nil, domain.ErrWorkoutSessionNotFound
	}
	if s.FinishedAt != nil {
		return nil, domain.ErrWorkoutSessionFinished
	}
	s.FinishedAt = &finishedAt
	s.Notes = notes
	r.sessions[sessionID] = s
	return &s, nil
}

func (r *httpWorkoutRepo) ListExerciseHistory(_ context.Context, userID, exerciseID uuid.UUID, limit int) ([]entity.WorkoutSet, error) {
	var out []entity.WorkoutSet
	for _, ws := range r.sets {
		s, ok := r.sessions[ws.SessionID]
		if !ok || s.UserID != userID || ws.ExerciseID != exerciseID {
			continue
		}
		out = append(out, ws)
		if len(out) >= limit {
			break
		}
	}
	return out, nil
}

func (r *httpWorkoutRepo) ListFinishedByUserAndDateRange(_ context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.WorkoutSession, error) {
	var out []entity.WorkoutSession
	for _, s := range r.sessions {
		if s.UserID == userID && s.FinishedAt != nil && !s.StartedAt.Before(startUTC) && s.StartedAt.Before(endUTC) {
			out = append(out, s)
		}
	}
	return out, nil
}

type httpSpinningRepo struct {
	items []entity.SpinningSession
}

func (r *httpSpinningRepo) Create(_ context.Context, s *entity.SpinningSession) error {
	id, _ := uuid.NewV7()
	s.ID = id
	r.items = append(r.items, *s)
	return nil
}

func (r *httpSpinningRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.SpinningSession, error) {
	var out []entity.SpinningSession
	for _, s := range r.items {
		if s.UserID == userID && !s.PerformedAt.Before(startUTC) && s.PerformedAt.Before(endUTC) {
			out = append(out, s)
		}
	}
	return out, nil
}

var (
	_ repository.ExerciseRepository = (*httpExerciseRepo)(nil)
	_ repository.RoutineRepository  = (*httpRoutineRepo)(nil)
	_ repository.WorkoutRepository  = (*httpWorkoutRepo)(nil)
	_ repository.SpinningRepository = (*httpSpinningRepo)(nil)
)

func TestTrainingHTTPFlowAndMultiTenantIsolation(t *testing.T) {
	jwt := security.NewJWTProvider("test-secret-0123456789abcdef012345")
	userA := uuid.New()
	userB := uuid.New()
	tokenA, _, _ := jwt.NewAccessToken(userA)
	tokenB, _, _ := jwt.NewAccessToken(userB)

	exRepo := newHTTPExerciseRepo()
	rtRepo := &httpRoutineRepo{}
	wkRepo := &httpWorkoutRepo{}
	spRepo := &httpSpinningRepo{}

	router := fchttp.NewRouter(fchttp.Handlers{
		Health: handler.NewHealthHandler(nil),
		Auth:   &handler.AuthHandler{},
		Training: handler.NewTrainingHandler(
			apptraining.NewSearchExercisesUseCase(exRepo),
			apptraining.NewCreateExerciseUseCase(exRepo),
			apptraining.NewListWeeklyRoutinesUseCase(rtRepo),
			apptraining.NewUpsertRoutineDayUseCase(rtRepo, exRepo),
			apptraining.NewStartWorkoutSessionUseCase(wkRepo, rtRepo),
			apptraining.NewLogWorkoutSetUseCase(wkRepo, exRepo),
			apptraining.NewFinishWorkoutSessionUseCase(wkRepo),
			apptraining.NewGetExerciseHistoryUseCase(wkRepo, exRepo),
			apptraining.NewLogSpinningSessionUseCase(spRepo, nil),
			apptraining.NewGetDailySpinningUseCase(spRepo),
		),
		Tokens: jwt,
	})

	doReq := func(method, path, tok string, body any) *httptest.ResponseRecorder {
		var buf bytes.Buffer
		if body != nil {
			_ = json.NewEncoder(&buf).Encode(body)
		}
		req := httptest.NewRequest(method, path, &buf)
		req.Header.Set("Authorization", "Bearer "+tok)
		req.Header.Set("Content-Type", "application/json")
		rr := httptest.NewRecorder()
		router.ServeHTTP(rr, req)
		return rr
	}

	// 1. Search seeded exercises.
	rr := doReq(http.MethodGet, "/api/v1/exercises?muscle_group=chest", tokenA, nil)
	if rr.Code != http.StatusOK {
		t.Fatalf("GET /exercises status = %d, body = %s", rr.Code, rr.Body.String())
	}

	// 2. Upsert Monday routine.
	globalExID := "01931000-0000-7000-8000-000000000001"
	rr = doReq(http.MethodPut, "/api/v1/routines/1", tokenA, map[string]any{
		"title":                  "Pecho y Tríceps",
		"include_daily_spinning": true,
		"exercises": []map[string]any{
			{
				"exercise_id":  globalExID,
				"sort_order":   0,
				"target_sets":  4,
				"target_reps":  "8-10",
				"rest_seconds": 90,
			},
		},
	})
	if rr.Code != http.StatusOK {
		t.Fatalf("PUT /routines/1 status = %d, body = %s", rr.Code, rr.Body.String())
	}

	// 3. Start workout session as userA.
	rr = doReq(http.MethodPost, "/api/v1/workouts/sessions", tokenA, map[string]any{
		"title": "Pecho A",
	})
	if rr.Code != http.StatusCreated {
		t.Fatalf("POST /workouts/sessions status = %d, body = %s", rr.Code, rr.Body.String())
	}
	var sessResp struct {
		ID string `json:"id"`
	}
	_ = json.Unmarshal(rr.Body.Bytes(), &sessResp)

	// 4. UserB cannot log set into userA's session (must be 404).
	rr = doReq(http.MethodPost, "/api/v1/workouts/sessions/"+sessResp.ID+"/sets", tokenB, map[string]any{
		"exercise_id":  globalExID,
		"set_number":   1,
		"reps":         8,
		"weight_value": 60,
		"weight_unit":  "kg",
	})
	if rr.Code != http.StatusNotFound {
		t.Fatalf("foreign session set status = %d, want 404", rr.Code)
	}

	// 5. UserA logs a set and finishes session.
	rr = doReq(http.MethodPost, "/api/v1/workouts/sessions/"+sessResp.ID+"/sets", tokenA, map[string]any{
		"exercise_id":  globalExID,
		"set_number":   1,
		"reps":         8,
		"weight_value": 60,
		"weight_unit":  "kg",
		"rpe":          8.5,
	})
	if rr.Code != http.StatusCreated {
		t.Fatalf("POST set status = %d, body = %s", rr.Code, rr.Body.String())
	}

	rr = doReq(http.MethodPost, "/api/v1/workouts/sessions/"+sessResp.ID+"/finish", tokenA, map[string]any{})
	if rr.Code != http.StatusOK {
		t.Fatalf("POST finish status = %d, body = %s", rr.Code, rr.Body.String())
	}

	// 6. History scoped to userA vs userB.
	rr = doReq(http.MethodGet, "/api/v1/exercises/"+globalExID+"/history?limit=10", tokenA, nil)
	if rr.Code != http.StatusOK {
		t.Fatalf("GET history status = %d", rr.Code)
	}
	var histA struct {
		Sets []any `json:"sets"`
	}
	_ = json.Unmarshal(rr.Body.Bytes(), &histA)
	if len(histA.Sets) != 1 {
		t.Fatalf("userA history count = %d, want 1", len(histA.Sets))
	}

	rr = doReq(http.MethodGet, "/api/v1/exercises/"+globalExID+"/history?limit=10", tokenB, nil)
	var histB struct {
		Sets []any `json:"sets"`
	}
	_ = json.Unmarshal(rr.Body.Bytes(), &histB)
	if len(histB.Sets) != 0 {
		t.Fatalf("userB history leaked: %d", len(histB.Sets))
	}

	// 6b. Unknown exercise ID -> 404; userA's private exercise queried by userB -> 404.
	rr = doReq(http.MethodGet, "/api/v1/exercises/"+uuid.NewString()+"/history", tokenA, nil)
	if rr.Code != http.StatusNotFound {
		t.Fatalf("unknown exercise history status = %d, want 404", rr.Code)
	}

	rr = doReq(http.MethodPost, "/api/v1/exercises", tokenA, map[string]any{
		"name":         "Press privado A",
		"muscle_group": "chest",
	})
	if rr.Code != http.StatusCreated {
		t.Fatalf("POST /exercises status = %d", rr.Code)
	}
	var privEx struct {
		ID string `json:"id"`
	}
	_ = json.Unmarshal(rr.Body.Bytes(), &privEx)

	rr = doReq(http.MethodGet, "/api/v1/exercises/"+privEx.ID+"/history", tokenB, nil)
	if rr.Code != http.StatusNotFound {
		t.Fatalf("foreign private exercise history status = %d, want 404", rr.Code)
	}

	// 7. Spinning log + daily summary.
	rr = doReq(http.MethodPost, "/api/v1/cardio/spinning", tokenA, map[string]any{
		"duration_minutes": 30,
		"resistance_level": 6,
		"avg_heart_rate":   145,
	})
	if rr.Code != http.StatusCreated {
		t.Fatalf("POST /cardio/spinning status = %d, body = %s", rr.Code, rr.Body.String())
	}

	rr = doReq(http.MethodGet, "/api/v1/cardio/spinning/daily?tz=UTC", tokenA, nil)
	if rr.Code != http.StatusOK {
		t.Fatalf("GET /cardio/spinning/daily status = %d, body = %s", rr.Code, rr.Body.String())
	}
}
