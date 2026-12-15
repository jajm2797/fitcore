package training_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/training"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

type fakeExerciseRepo struct {
	items map[uuid.UUID]entity.Exercise
}

func newFakeExerciseRepo() *fakeExerciseRepo {
	id1 := uuid.MustParse("01931000-0000-7000-8000-000000000001")
	return &fakeExerciseRepo{
		items: map[uuid.UUID]entity.Exercise{
			id1: {ID: id1, Name: "Press de banca", MuscleGroup: entity.MuscleGroupChest},
		},
	}
}

func (f *fakeExerciseRepo) Search(_ context.Context, userID uuid.UUID, mg *entity.MuscleGroup, _ string, limit int) ([]entity.Exercise, error) {
	var out []entity.Exercise
	for _, ex := range f.items {
		if ex.UserID != nil && *ex.UserID != userID {
			continue
		}
		if mg != nil && ex.MuscleGroup != *mg {
			continue
		}
		out = append(out, ex)
		if len(out) >= limit {
			break
		}
	}
	return out, nil
}

func (f *fakeExerciseRepo) Create(_ context.Context, ex *entity.Exercise) error {
	id, _ := uuid.NewV7()
	ex.ID = id
	ex.CreatedAt = time.Now().UTC()
	f.items[id] = *ex
	return nil
}

func (f *fakeExerciseRepo) FindAccessibleByIDs(_ context.Context, userID uuid.UUID, ids []uuid.UUID) (map[uuid.UUID]entity.Exercise, error) {
	out := make(map[uuid.UUID]entity.Exercise)
	for _, id := range ids {
		if ex, ok := f.items[id]; ok && (ex.UserID == nil || *ex.UserID == userID) {
			out[id] = ex
		}
	}
	return out, nil
}

type fakeRoutineRepo struct {
	byUser map[uuid.UUID]map[int]entity.WeeklyRoutine
}

func newFakeRoutineRepo() *fakeRoutineRepo {
	return &fakeRoutineRepo{byUser: make(map[uuid.UUID]map[int]entity.WeeklyRoutine)}
}

func (f *fakeRoutineRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error) {
	var out []entity.WeeklyRoutine
	for _, r := range f.byUser[userID] {
		out = append(out, r)
	}
	return out, nil
}

func (f *fakeRoutineRepo) FindByUserAndWeekday(_ context.Context, userID uuid.UUID, weekday int) (*entity.WeeklyRoutine, error) {
	if r, ok := f.byUser[userID][weekday]; ok {
		return &r, nil
	}
	return nil, domain.ErrRoutineNotFound
}

func (f *fakeRoutineRepo) ReplaceDay(_ context.Context, routine *entity.WeeklyRoutine) error {
	if f.byUser[routine.UserID] == nil {
		f.byUser[routine.UserID] = make(map[int]entity.WeeklyRoutine)
	}
	id, _ := uuid.NewV7()
	routine.ID = id
	f.byUser[routine.UserID][routine.Weekday] = *routine
	return nil
}

type fakeWorkoutRepo struct {
	sessions map[uuid.UUID]entity.WorkoutSession
	sets     []entity.WorkoutSet
}

func newFakeWorkoutRepo() *fakeWorkoutRepo {
	return &fakeWorkoutRepo{sessions: make(map[uuid.UUID]entity.WorkoutSession)}
}

func (f *fakeWorkoutRepo) CreateSession(_ context.Context, s *entity.WorkoutSession) error {
	id, _ := uuid.NewV7()
	s.ID = id
	f.sessions[id] = *s
	return nil
}

func (f *fakeWorkoutRepo) FindSessionByIDAndUser(_ context.Context, sessionID, userID uuid.UUID) (*entity.WorkoutSession, error) {
	s, ok := f.sessions[sessionID]
	if !ok || s.UserID != userID {
		return nil, domain.ErrWorkoutSessionNotFound
	}
	return &s, nil
}

func (f *fakeWorkoutRepo) AddSet(_ context.Context, userID uuid.UUID, set *entity.WorkoutSet) error {
	s, ok := f.sessions[set.SessionID]
	if !ok || s.UserID != userID {
		return domain.ErrWorkoutSessionNotFound
	}
	if s.FinishedAt != nil {
		return domain.ErrWorkoutSessionFinished
	}
	id, _ := uuid.NewV7()
	set.ID = id
	f.sets = append(f.sets, *set)
	return nil
}

func (f *fakeWorkoutRepo) FinishSession(_ context.Context, sessionID, userID uuid.UUID, finishedAt time.Time, notes *string) (*entity.WorkoutSession, error) {
	s, ok := f.sessions[sessionID]
	if !ok || s.UserID != userID {
		return nil, domain.ErrWorkoutSessionNotFound
	}
	if s.FinishedAt != nil {
		return nil, domain.ErrWorkoutSessionFinished
	}
	s.FinishedAt = &finishedAt
	if notes != nil {
		s.Notes = notes
	}
	f.sessions[sessionID] = s
	return &s, nil
}

func (f *fakeWorkoutRepo) ListExerciseHistory(_ context.Context, userID, exerciseID uuid.UUID, limit int) ([]entity.WorkoutSet, error) {
	var out []entity.WorkoutSet
	for _, ws := range f.sets {
		s, ok := f.sessions[ws.SessionID]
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

func (f *fakeWorkoutRepo) ListFinishedByUserAndDateRange(_ context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.WorkoutSession, error) {
	var out []entity.WorkoutSession
	for _, s := range f.sessions {
		if s.UserID == userID && s.FinishedAt != nil && !s.StartedAt.Before(startUTC) && s.StartedAt.Before(endUTC) {
			out = append(out, s)
		}
	}
	return out, nil
}

type fakeSpinningRepo struct {
	items []entity.SpinningSession
}

func (f *fakeSpinningRepo) Create(_ context.Context, s *entity.SpinningSession) error {
	id, _ := uuid.NewV7()
	s.ID = id
	f.items = append(f.items, *s)
	return nil
}

func (f *fakeSpinningRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, startUTC, endUTC time.Time) ([]entity.SpinningSession, error) {
	var out []entity.SpinningSession
	for _, s := range f.items {
		if s.UserID == userID && !s.PerformedAt.Before(startUTC) && s.PerformedAt.Before(endUTC) {
			out = append(out, s)
		}
	}
	return out, nil
}

type fakeWeightRepo struct {
	latest *entity.WeightLog
}

func (f *fakeWeightRepo) Create(_ context.Context, _ *entity.WeightLog) error { return nil }
func (f *fakeWeightRepo) FindLatestByUserID(_ context.Context, _ uuid.UUID) (*entity.WeightLog, error) {
	if f.latest == nil {
		return nil, domain.ErrWeightLogNotFound
	}
	return f.latest, nil
}
func (f *fakeWeightRepo) ListByUserID(_ context.Context, _ uuid.UUID, _, _ int) ([]entity.WeightLog, error) {
	return nil, nil
}
func (f *fakeWeightRepo) ListByUserAndDateRange(_ context.Context, _ uuid.UUID, _, _ time.Time) ([]entity.WeightLog, error) {
	return nil, nil
}

var (
	_ repository.ExerciseRepository = (*fakeExerciseRepo)(nil)
	_ repository.RoutineRepository  = (*fakeRoutineRepo)(nil)
	_ repository.WorkoutRepository  = (*fakeWorkoutRepo)(nil)
	_ repository.SpinningRepository = (*fakeSpinningRepo)(nil)
)

func TestTrainingUseCasesAndIsolation(t *testing.T) {
	ctx := context.Background()
	userA := uuid.New()
	userB := uuid.New()

	exRepo := newFakeExerciseRepo()
	routineRepo := newFakeRoutineRepo()
	workoutRepo := newFakeWorkoutRepo()
	spinRepo := &fakeSpinningRepo{}
	weightRepo := &fakeWeightRepo{latest: &entity.WeightLog{WeightKg: 80}}

	// Custom exercise owned by userA must not be accessible to userB.
	createEx := training.NewCreateExerciseUseCase(exRepo)
	customEx, err := createEx.Execute(ctx, training.CreateExerciseInput{
		UserID:      userA,
		Name:        "Press con banda",
		MuscleGroup: entity.MuscleGroupChest,
	})
	if err != nil {
		t.Fatalf("create exercise: %v", err)
	}

	upsertRoutine := training.NewUpsertRoutineDayUseCase(routineRepo, exRepo)
	if _, err := upsertRoutine.Execute(ctx, training.UpsertRoutineDayInput{
		UserID:  userB,
		Weekday: 1,
		Title:   "Empuje",
		Exercises: []training.RoutineExerciseSlotInput{
			{ExerciseID: customEx.ID, SortOrder: 0, TargetSets: 3, TargetReps: "8-12", RestSeconds: 90},
		},
	}); !errors.Is(err, domain.ErrValidation) {
		t.Fatalf("expected validation error for foreign custom exercise, got %v", err)
	}

	// Start session as userA; userB cannot log sets or finish it.
	startUC := training.NewStartWorkoutSessionUseCase(workoutRepo, routineRepo)
	sess, err := startUC.Execute(ctx, training.StartWorkoutSessionInput{UserID: userA, Title: "Push A"})
	if err != nil {
		t.Fatalf("start session: %v", err)
	}

	logSetUC := training.NewLogWorkoutSetUseCase(workoutRepo, exRepo)
	globalID := uuid.MustParse("01931000-0000-7000-8000-000000000001")
	if _, err := logSetUC.Execute(ctx, training.LogWorkoutSetInput{
		UserID:      userB,
		SessionID:   sess.ID,
		ExerciseID:  globalID,
		SetNumber:   1,
		Reps:        8,
		WeightValue: 60,
		WeightUnit:  entity.WeightUnitKg,
	}); !errors.Is(err, domain.ErrWorkoutSessionNotFound) {
		t.Fatalf("expected ErrWorkoutSessionNotFound for userB, got %v", err)
	}

	if _, err := logSetUC.Execute(ctx, training.LogWorkoutSetInput{
		UserID:      userA,
		SessionID:   sess.ID,
		ExerciseID:  globalID,
		SetNumber:   1,
		Reps:        8,
		WeightValue: 60,
		WeightUnit:  entity.WeightUnitKg,
	}); err != nil {
		t.Fatalf("log set userA: %v", err)
	}

	// Spinning calories estimation & daily summary.
	logSpinUC := training.NewLogSpinningSessionUseCase(spinRepo, weightRepo)
	spinSess, err := logSpinUC.Execute(ctx, training.LogSpinningSessionInput{
		UserID:          userA,
		DurationMinutes: 40,
		ResistanceLevel: 7,
	})
	if err != nil || spinSess.CaloriesBurned <= 0 {
		t.Fatalf("log spinning: %v, cal=%v", err, spinSess)
	}

	dailySpinUC := training.NewGetDailySpinningUseCase(spinRepo)
	summary, err := dailySpinUC.Execute(ctx, userA, time.Now().UTC(), time.UTC)
	if err != nil || summary.TotalDurationMinutes != 40 {
		t.Fatalf("daily spinning: %+v, err=%v", summary, err)
	}

	// History for unknown or another user's private exercise must return ErrExerciseNotFound.
	histUC := training.NewGetExerciseHistoryUseCase(workoutRepo, exRepo)
	if _, err := histUC.Execute(ctx, userA, uuid.New(), 10); !errors.Is(err, domain.ErrExerciseNotFound) {
		t.Fatalf("expected ErrExerciseNotFound for unknown id, got %v", err)
	}
	if _, err := histUC.Execute(ctx, userB, customEx.ID, 10); !errors.Is(err, domain.ErrExerciseNotFound) {
		t.Fatalf("expected ErrExerciseNotFound for foreign private exercise, got %v", err)
	}
}
