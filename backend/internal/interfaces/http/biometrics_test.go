package http_test

import (
	"context"
	"fmt"
	"net/http"
	"sort"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	appanthro "github.com/jajm2797/fitcore/backend/internal/application/anthropometry"
	apphealth "github.com/jajm2797/fitcore/backend/internal/application/health"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/service"
	fchttp "github.com/jajm2797/fitcore/backend/internal/interfaces/http"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/handler"
)

type memBiometricsRepo struct {
	profiles map[uuid.UUID]entity.UserBiometrics
}

func (m *memBiometricsRepo) Upsert(_ context.Context, b *entity.UserBiometrics) error {
	if m.profiles == nil {
		m.profiles = make(map[uuid.UUID]entity.UserBiometrics)
	}
	if existing, ok := m.profiles[b.UserID]; ok {
		b.ID = existing.ID
		b.CreatedAt = existing.CreatedAt
	} else {
		id, _ := uuid.NewV7()
		b.ID = id
		b.CreatedAt = time.Now().UTC()
	}
	m.profiles[b.UserID] = *b
	return nil
}

func (m *memBiometricsRepo) FindByUserID(_ context.Context, userID uuid.UUID) (*entity.UserBiometrics, error) {
	p, ok := m.profiles[userID]
	if !ok {
		return nil, domain.ErrBiometricsNotFound
	}
	cp := p
	return &cp, nil
}

type memWeightsRepo struct {
	logs []entity.WeightLog
}

func (m *memWeightsRepo) Create(_ context.Context, w *entity.WeightLog) error {
	id, _ := uuid.NewV7()
	w.ID = id
	m.logs = append(m.logs, *w)
	return nil
}

func (m *memWeightsRepo) FindLatestByUserID(_ context.Context, userID uuid.UUID) (*entity.WeightLog, error) {
	var list []entity.WeightLog
	for _, l := range m.logs {
		if l.UserID == userID {
			list = append(list, l)
		}
	}
	if len(list) == 0 {
		return nil, domain.ErrWeightLogNotFound
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].RecordedAt.After(list[j].RecordedAt)
	})
	latest := list[0]
	return &latest, nil
}

func (m *memWeightsRepo) ListByUserID(_ context.Context, userID uuid.UUID, limit, offset int) ([]entity.WeightLog, error) {
	var list []entity.WeightLog
	for _, l := range m.logs {
		if l.UserID == userID {
			list = append(list, l)
		}
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].RecordedAt.After(list[j].RecordedAt)
	})
	if offset >= len(list) {
		return []entity.WeightLog{}, nil
	}
	end := offset + limit
	if end > len(list) {
		end = len(list)
	}
	return list[offset:end], nil
}

func (m *memWeightsRepo) ListByUserAndDateRange(_ context.Context, userID uuid.UUID, start, end time.Time) ([]entity.WeightLog, error) {
	var list []entity.WeightLog
	for _, l := range m.logs {
		if l.UserID == userID && !l.RecordedAt.Before(start) && l.RecordedAt.Before(end) {
			list = append(list, l)
		}
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].RecordedAt.Before(list[j].RecordedAt)
	})
	return list, nil
}

func newBiometricsTestRouter() http.Handler {
	bioRepo := &memBiometricsRepo{}
	weightRepo := &memWeightsRepo{}
	calc := service.NewMetabolicCalculator()

	bioHandler := handler.NewBiometricsHandler(
		appanthro.NewUpsertBiometricProfileUseCase(bioRepo, weightRepo, calc),
		appanthro.NewGetBiometricSummaryUseCase(bioRepo, weightRepo, calc),
		appanthro.NewLogWeightUseCase(weightRepo),
		appanthro.NewListWeightLogsUseCase(weightRepo),
	)
	return fchttp.NewRouter(fchttp.Handlers{
		Health:     handler.NewHealthHandler(apphealth.NewCheckUseCase(fakePing{})),
		Auth:       handler.NewAuthHandler(fakeGoogle{}, fakeGoogle{}),
		Users:      handler.NewUserHandler(fakeMe{}),
		Biometrics: bioHandler,
		Tokens:     jwtp,
	})
}

func TestBiometricsEndpoints(t *testing.T) {
	h := newBiometricsTestRouter()
	uid, _ := uuid.NewV7()
	access, _, _ := jwtp.NewAccessToken(uid)

	// Unauthenticated calls must return 401.
	for _, ep := range []struct{ method, path string }{
		{"PUT", "/api/v1/biometrics/profile"},
		{"GET", "/api/v1/biometrics/summary"},
		{"POST", "/api/v1/biometrics/weights"},
		{"GET", "/api/v1/biometrics/weights"},
	} {
		if rec, _ := do(h, ep.method, ep.path, "", ""); rec.Code != http.StatusUnauthorized {
			t.Fatalf("%s %s without token: got %d, want 401", ep.method, ep.path, rec.Code)
		}
	}

	// Summary before onboarding must return 404 biometrics_not_found.
	rec, body := do(h, "GET", "/api/v1/biometrics/summary", "", access)
	if rec.Code != http.StatusNotFound {
		t.Fatalf("GET summary before profile: got %d %v, want 404", rec.Code, body)
	}

	// Invalid birth_date format -> 400.
	rec, _ = do(h, "PUT", "/api/v1/biometrics/profile", `{"birth_date":"not-a-date","biological_sex":"male","height_cm":178,"activity_level":"moderate","goal_type":"lose_fat"}`, access)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("bad birth_date: got %d, want 400", rec.Code)
	}

	// Domain validation failure (height out of range) -> 400.
	rec, _ = do(h, "PUT", "/api/v1/biometrics/profile", `{"birth_date":"1996-05-20","biological_sex":"male","height_cm":50,"activity_level":"moderate","goal_type":"lose_fat"}`, access)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("invalid height: got %d, want 400", rec.Code)
	}

	// Valid onboarding upsert with initial_weight_kg -> 200 with full metabolic metrics.
	rec, body = do(h, "PUT", "/api/v1/biometrics/profile", `{
		"birth_date": "1996-05-20",
		"biological_sex": "male",
		"height_cm": 180,
		"activity_level": "moderate",
		"goal_type": "lose_fat",
		"initial_weight_kg": 82.5,
		"body_fat_pct": 18.2
	}`, access)
	if rec.Code != http.StatusOK {
		t.Fatalf("PUT profile failed: got %d %v", rec.Code, body)
	}
	metrics, ok := body["metrics"].(map[string]any)
	if !ok || metrics["bmi"] == nil || metrics["target_calories"] == nil {
		t.Fatalf("expected metrics in PUT response, got %v", body)
	}

	// GET summary now succeeds with 200.
	rec, body = do(h, "GET", "/api/v1/biometrics/summary", "", access)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET summary failed: got %d %v", rec.Code, body)
	}

	// POST /weights logs a new weight entry (201 Created).
	newerTimestamp := time.Now().UTC().Add(time.Hour).Format(time.RFC3339)
	rec, body = do(h, "POST", "/api/v1/biometrics/weights", fmt.Sprintf(`{
		"weight_kg": 81.2,
		"body_fat_pct": 17.8,
		"waist_cm": 84.0,
		"notes": "Morning fasted",
		"recorded_at": %q
	}`, newerTimestamp), access)
	if rec.Code != http.StatusCreated || body["weight_kg"] != 81.2 {
		t.Fatalf("POST weights failed: got %d %v", rec.Code, body)
	}

	// Invalid weight (< 30 kg) -> 400.
	rec, _ = do(h, "POST", "/api/v1/biometrics/weights", `{"weight_kg": 10}`, access)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid weight_kg, got %d", rec.Code)
	}

	// GET /weights returns paginated history ordered by recorded_at DESC.
	rec, body = do(h, "GET", "/api/v1/biometrics/weights?limit=10&offset=0", "", access)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET weights failed: got %d %v", rec.Code, body)
	}
	items := body["items"].([]any)
	if len(items) != 2 {
		t.Fatalf("expected 2 weight entries, got %d", len(items))
	}
	first := items[0].(map[string]any)
	if first["weight_kg"] != 81.2 {
		t.Fatalf("expected newest entry 81.2 first, got %v", first["weight_kg"])
	}

	// Invalid pagination params -> 400.
	if rec, _ := do(h, "GET", "/api/v1/biometrics/weights?limit=0", "", access); rec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for limit=0, got %d", rec.Code)
	}

	t.Run("multibyte_utf8_notes_counted_by_runes", func(t *testing.T) {
		// 500 multi-byte runes (1000 UTF-8 bytes) must be accepted.
		validNotes := strings.Repeat("á", 500)
		payload500 := fmt.Sprintf(`{"weight_kg": 81.0, "notes": %q, "recorded_at": "2026-12-10T06:00:00Z"}`, validNotes)
		if rec, resBody := do(h, "POST", "/api/v1/biometrics/weights", payload500, access); rec.Code != http.StatusCreated {
			t.Fatalf("expected 201 for 500-rune UTF-8 note, got %d %v", rec.Code, resBody)
		}

		// 501 runes must be rejected with 400 validation_error.
		invalidNotes := strings.Repeat("á", 501)
		payload501 := fmt.Sprintf(`{"weight_kg": 81.0, "notes": %q}`, invalidNotes)
		if rec, _ := do(h, "POST", "/api/v1/biometrics/weights", payload501, access); rec.Code != http.StatusBadRequest {
			t.Fatalf("expected 400 for 501-rune UTF-8 note, got %d", rec.Code)
		}
	})

	t.Run("anti_idor_tenant_isolation", func(t *testing.T) {
		uidB, _ := uuid.NewV7()
		accessB, _, _ := jwtp.NewAccessToken(uidB)

		// User B cannot read User A's biometric summary (even passing user_id query param).
		recB, bodyB := do(h, "GET", "/api/v1/biometrics/summary?user_id="+uid.String(), "", accessB)
		if recB.Code != http.StatusNotFound {
			t.Fatalf("User B GET summary should return 404, got %d %v", recB.Code, bodyB)
		}

		// User B cannot list User A's weight history.
		recB, bodyB = do(h, "GET", "/api/v1/biometrics/weights?user_id="+uid.String(), "", accessB)
		if recB.Code != http.StatusOK {
			t.Fatalf("User B GET weights failed: got %d %v", recB.Code, bodyB)
		}
		if itemsB := bodyB["items"].([]any); len(itemsB) != 0 {
			t.Fatalf("User B should see 0 weights before logging any, got %d", len(itemsB))
		}

		// User B attempting to overwrite User A by injecting user_id in JSON body only writes to User B.
		spoofedProfile := fmt.Sprintf(`{
			"user_id": %q,
			"birth_date": "1990-01-01",
			"biological_sex": "female",
			"height_cm": 162,
			"activity_level": "sedentary",
			"goal_type": "maintain",
			"initial_weight_kg": 58.0
		}`, uid.String())
		recB, bodyB = do(h, "PUT", "/api/v1/biometrics/profile", spoofedProfile, accessB)
		if recB.Code != http.StatusOK {
			t.Fatalf("User B PUT profile failed: got %d %v", recB.Code, bodyB)
		}
		profileB := bodyB["profile"].(map[string]any)
		if profileB["user_id"] != uidB.String() {
			t.Fatalf("User B profile user_id = %v, want %s", profileB["user_id"], uidB)
		}

		spoofedWeight := fmt.Sprintf(`{
			"user_id": %q,
			"weight_kg": 57.5,
			"recorded_at": "2026-12-12T08:00:00Z"
		}`, uid.String())
		recB, bodyB = do(h, "POST", "/api/v1/biometrics/weights", spoofedWeight, accessB)
		if recB.Code != http.StatusCreated || bodyB["user_id"] != uidB.String() {
			t.Fatalf("User B POST weight did not bind to User B: got %d %v", recB.Code, bodyB)
		}

		// Verify User A's biometric profile and latest weight remain intact.
		recA, bodyA := do(h, "GET", "/api/v1/biometrics/summary", "", access)
		if recA.Code != http.StatusOK {
			t.Fatalf("User A GET summary failed: got %d %v", recA.Code, bodyA)
		}
		profileA := bodyA["profile"].(map[string]any)
		latestA := bodyA["latest_weight"].(map[string]any)
		if profileA["user_id"] != uid.String() || profileA["height_cm"] != 180.0 || profileA["goal_type"] != "lose_fat" {
			t.Fatalf("User A profile was mutated by User B: %v", profileA)
		}
		if latestA["weight_kg"] != 81.2 {
			t.Fatalf("User A latest weight was mutated by User B: got %v, want 81.2", latestA["weight_kg"])
		}
	})
}
