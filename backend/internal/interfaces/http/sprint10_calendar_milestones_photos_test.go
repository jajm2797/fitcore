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

	appanalytics "github.com/jajm2797/fitcore/backend/internal/application/analytics"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type memProgressPhotoRepo struct {
	items []entity.ProgressPhoto
}

func (m *memProgressPhotoRepo) Create(_ context.Context, photo *entity.ProgressPhoto) error {
	photo.ID = uuid.Must(uuid.NewV7())
	photo.CreatedAt = time.Now().UTC()
	m.items = append(m.items, *photo)
	return nil
}

func (m *memProgressPhotoRepo) ListByUser(_ context.Context, userID uuid.UUID) ([]entity.ProgressPhoto, error) {
	var out []entity.ProgressPhoto
	for _, p := range m.items {
		if p.UserID == userID {
			out = append(out, p)
		}
	}
	return out, nil
}

func (m *memProgressPhotoRepo) DeleteByIDAndUser(_ context.Context, id, userID uuid.UUID) error {
	for i, p := range m.items {
		if p.ID == id && p.UserID == userID {
			m.items = append(m.items[:i], m.items[i+1:]...)
			return nil
		}
	}
	return domain.ErrProgressPhotoNotFound
}

type memMealRepoForCal struct {
	meals []entity.MealLog
}

func (m *memMealRepoForCal) Create(_ context.Context, _ *entity.MealLog) error { return nil }
func (m *memMealRepoForCal) CreateBatch(_ context.Context, _ []entity.MealLog) error { return nil }
func (m *memMealRepoForCal) DeleteByIDAndUser(_ context.Context, _, _ uuid.UUID) error {
	return nil
}
func (m *memMealRepoForCal) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.MealLog, error) {
	var out []entity.MealLog
	for _, item := range m.meals {
		if item.UserID == userID && !item.LoggedAt.Before(start) && item.LoggedAt.Before(end) {
			out = append(out, item)
		}
	}
	return out, nil
}

type memHydrationRepoForCal struct {
	logs []entity.HydrationLog
}

func (m *memHydrationRepoForCal) Create(_ context.Context, _ *entity.HydrationLog) error { return nil }
func (m *memHydrationRepoForCal) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.HydrationLog, error) {
	var out []entity.HydrationLog
	for _, item := range m.logs {
		if item.UserID == userID && !item.LoggedAt.Before(start) && item.LoggedAt.Before(end) {
			out = append(out, item)
		}
	}
	return out, nil
}

type memBioRepoForCal struct {
	bio *entity.UserBiometrics
}

func (m *memBioRepoForCal) Upsert(_ context.Context, _ *entity.UserBiometrics) error { return nil }
func (m *memBioRepoForCal) FindByUserID(_ context.Context, userID uuid.UUID) (*entity.UserBiometrics, error) {
	if m.bio != nil && m.bio.UserID == userID {
		return m.bio, nil
	}
	return nil, domain.ErrBiometricsNotFound
}

type memWeightRepoForCal struct {
	latest *entity.WeightLog
}

func (m *memWeightRepoForCal) Create(_ context.Context, _ *entity.WeightLog) error { return nil }
func (m *memWeightRepoForCal) FindLatestByUserID(_ context.Context, userID uuid.UUID) (*entity.WeightLog, error) {
	if m.latest != nil && m.latest.UserID == userID {
		return m.latest, nil
	}
	return nil, domain.ErrWeightLogNotFound
}
func (m *memWeightRepoForCal) ListByUserID(_ context.Context, _ uuid.UUID, _, _ int) ([]entity.WeightLog, error) {
	return nil, nil
}
func (m *memWeightRepoForCal) ListByUserAndDateRange(_ context.Context, _ uuid.UUID, _, _ time.Time) ([]entity.WeightLog, error) {
	return nil, nil
}

type memActivityRepoForCal struct{}

func (m *memActivityRepoForCal) Create(_ context.Context, _ *entity.ActivityLog) error { return nil }
func (m *memActivityRepoForCal) ListByUserAndDateRange(_ context.Context, _ uuid.UUID, _, _ time.Time) ([]entity.ActivityLog, error) {
	return nil, nil
}
func (m *memActivityRepoForCal) DeleteByIDAndUser(_ context.Context, _, _ uuid.UUID) error {
	return nil
}

func TestSprint10CalendarMilestonesAndPhotosHTTP(t *testing.T) {
	jwt := security.NewJWTProvider("test-secret-key-at-least-32-bytes-long")
	userA := uuid.Must(uuid.NewV7())
	userB := uuid.Must(uuid.NewV7())
	tokenA, _, _ := jwt.NewAccessToken(userA)
	tokenB, _, _ := jwt.NewAccessToken(userB)

	now := time.Now().UTC()
	today := time.Date(now.Year(), now.Month(), now.Day(), 12, 0, 0, 0, time.UTC)

	bioRepo := &memBioRepoForCal{
		bio: &entity.UserBiometrics{
			UserID:        userA,
			BirthDate:     time.Date(1995, 1, 1, 0, 0, 0, 0, time.UTC),
			BiologicalSex: entity.BiologicalSexMale,
			HeightCm:      175,
			ActivityLevel: entity.ActivityLevelModerate,
			GoalType:      entity.GoalTypeMaintain,
		},
	}
	weightRepo := &memWeightRepoForCal{
		latest: &entity.WeightLog{UserID: userA, WeightKg: 75, RecordedAt: today},
	}
	mealRepo := &memMealRepoForCal{
		meals: []entity.MealLog{
			{UserID: userA, Calories: 2000, LoggedAt: today},
		},
	}
	hydrationRepo := &memHydrationRepoForCal{
		logs: []entity.HydrationLog{
			{UserID: userA, AmountMl: 1500, LoggedAt: today},
		},
	}
	photoRepo := &memProgressPhotoRepo{}
	calc := service.NewMetabolicCalculator()

	analyticsHandler := handler.NewAnalyticsHandler(nil).
		WithCalendar(appanalytics.NewGetCalendarUseCase(bioRepo, weightRepo, mealRepo, hydrationRepo, calc)).
		WithMilestones(appanalytics.NewGetMilestonesUseCase(weightRepo, mealRepo, hydrationRepo, &memActivityRepoForCal{}, nil, nil))

	photosHandler := handler.NewProgressPhotosHandler(
		appanalytics.NewListProgressPhotosUseCase(photoRepo),
		appanalytics.NewCreateProgressPhotoUseCase(photoRepo),
		appanalytics.NewDeleteProgressPhotoUseCase(photoRepo),
	)

	router := fchttp.NewRouter(fchttp.Handlers{
		Health:         &handler.HealthHandler{},
		Analytics:      analyticsHandler,
		ProgressPhotos: photosHandler,
		Tokens:         jwt,
	})

	t.Run("calendar returns day rings and rejects >62 day range", func(t *testing.T) {
		startStr := today.AddDate(0, 0, -2).Format("2006-01-02")
		endStr := today.Format("2006-01-02")
		req := httptest.NewRequest(http.MethodGet, "/api/v1/analytics/calendar?start="+startStr+"&end="+endStr+"&tz_offset=0", nil)
		req.Header.Set("Authorization", "Bearer "+tokenA)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var got struct {
			Days []struct {
				Date   string `json:"date"`
				Status string `json:"status"`
			} `json:"days"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode calendar: %v", err)
		}
		if len(got.Days) != 3 || got.Days[0].Status != "empty" || got.Days[2].Status != "on_target" {
			t.Fatalf("unexpected calendar days: %+v", got.Days)
		}

		// > 62 days returns 400.
		badReq := httptest.NewRequest(http.MethodGet, "/api/v1/analytics/calendar?start=2026-01-01&end=2026-04-01", nil)
		badReq.Header.Set("Authorization", "Bearer "+tokenA)
		badRec := httptest.NewRecorder()
		router.ServeHTTP(badRec, badReq)
		if badRec.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for >62 days, got %d", badRec.Code)
		}
	})

	t.Run("milestones returns real streaks and badges", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/analytics/milestones?tz_offset=0", nil)
		req.Header.Set("Authorization", "Bearer "+tokenA)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200, got %d: %s", rec.Code, rec.Body.String())
		}
		var got struct {
			CurrentStreak int    `json:"current_streak"`
			WeekDays      []bool `json:"week_days"`
			UnlockedCount int    `json:"unlocked_count"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
			t.Fatalf("decode milestones: %v", err)
		}
		if got.CurrentStreak != 1 || len(got.WeekDays) != 7 || got.UnlockedCount < 1 {
			t.Fatalf("unexpected milestones payload: %+v", got)
		}
	})

	t.Run("progress photos CRUD validates relative filename and enforces ownership", func(t *testing.T) {
		// Reject path traversal, dot, and null byte filenames.
		for _, badName := range []string{`../secret.jpg`, `.`, `photo\u0000.jpg`} {
			badBody := bytes.NewBufferString(`{"file_name":"` + badName + `","category":"front"}`)
			badReq := httptest.NewRequest(http.MethodPost, "/api/v1/progress/photos", badBody)
			badReq.Header.Set("Authorization", "Bearer "+tokenA)
			badReq.Header.Set("Content-Type", "application/json")
			badRec := httptest.NewRecorder()
			router.ServeHTTP(badRec, badReq)
			if badRec.Code != http.StatusBadRequest {
				t.Fatalf("expected 400 for invalid filename %q, got %d: %s", badName, badRec.Code, badRec.Body.String())
			}
		}

		// User A creates a valid photo metadata entry.
		okBody := bytes.NewBufferString(`{"file_name":"front_20261217.jpg","category":"front","weight_kg_snapshot":75.2}`)
		createReq := httptest.NewRequest(http.MethodPost, "/api/v1/progress/photos", okBody)
		createReq.Header.Set("Authorization", "Bearer "+tokenA)
		createReq.Header.Set("Content-Type", "application/json")
		createRec := httptest.NewRecorder()
		router.ServeHTTP(createRec, createReq)
		if createRec.Code != http.StatusCreated {
			t.Fatalf("expected 201, got %d: %s", createRec.Code, createRec.Body.String())
		}
		var created struct {
			ID       string `json:"id"`
			FileName string `json:"file_name"`
		}
		if err := json.Unmarshal(createRec.Body.Bytes(), &created); err != nil {
			t.Fatalf("decode created photo: %v", err)
		}

		// User B cannot see or delete User A's photo.
		listBReq := httptest.NewRequest(http.MethodGet, "/api/v1/progress/photos", nil)
		listBReq.Header.Set("Authorization", "Bearer "+tokenB)
		listBRec := httptest.NewRecorder()
		router.ServeHTTP(listBRec, listBReq)
		var listB struct {
			Photos []any `json:"photos"`
		}
		_ = json.Unmarshal(listBRec.Body.Bytes(), &listB)
		if len(listB.Photos) != 0 {
			t.Fatalf("expected 0 photos for user B, got %d", len(listB.Photos))
		}

		delBReq := httptest.NewRequest(http.MethodDelete, "/api/v1/progress/photos/"+created.ID, nil)
		delBReq.Header.Set("Authorization", "Bearer "+tokenB)
		delBRec := httptest.NewRecorder()
		router.ServeHTTP(delBRec, delBReq)
		if delBRec.Code != http.StatusNotFound {
			t.Fatalf("expected 404 when user B deletes user A's photo, got %d", delBRec.Code)
		}

		// User A deletes own photo.
		delAReq := httptest.NewRequest(http.MethodDelete, "/api/v1/progress/photos/"+created.ID, nil)
		delAReq.Header.Set("Authorization", "Bearer "+tokenA)
		delARec := httptest.NewRecorder()
		router.ServeHTTP(delARec, delAReq)
		if delARec.Code != http.StatusNoContent {
			t.Fatalf("expected 204 for owner delete, got %d", delARec.Code)
		}
	})
}
