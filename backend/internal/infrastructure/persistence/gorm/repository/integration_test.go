package repository_test

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	gormdb "github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/repository"
)

// TestPostgresRepositories runs against a migrated PostgreSQL instance when TEST_DATABASE_URL is set.
func TestPostgresRepositories(t *testing.T) {
	dsn := os.Getenv("TEST_DATABASE_URL")
	if dsn == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	db, err := gormdb.Open(dsn)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	users := repository.NewPostgresUserRepository(db)
	tokens := repository.NewPostgresRefreshTokenRepository(db)
	biometrics := repository.NewPostgresBiometricsRepository(db)
	weights := repository.NewPostgresWeightLogRepository(db)

	// Empty ID: BeforeCreate must assign a UUIDv7.
	sub := "it-" + uuid.NewString()
	u := &entity.User{Email: sub + "@example.com", FullName: "IT", AuthProvider: entity.AuthProviderGoogle, GoogleSub: &sub}
	if err := users.Create(ctx, u); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Exec("DELETE FROM users WHERE id = ?", u.ID) })
	if u.ID.Version() != 7 {
		t.Fatalf("uuid version = %d", u.ID.Version())
	}

	for name, find := range map[string]func() (*entity.User, error){
		"id":    func() (*entity.User, error) { return users.FindByID(ctx, u.ID) },
		"email": func() (*entity.User, error) { return users.FindByEmail(ctx, u.Email) },
		"sub":   func() (*entity.User, error) { return users.FindByGoogleSub(ctx, sub) },
	} {
		got, err := find()
		if err != nil || got.ID != u.ID {
			t.Fatalf("find by %s: %v %v", name, got, err)
		}
	}
	if _, err := users.FindByID(ctx, uuid.New()); !errors.Is(err, domain.ErrUserNotFound) {
		t.Fatalf("err = %v", err)
	}

	u.FullName = "Renamed"
	if err := users.Update(ctx, u); err != nil {
		t.Fatal(err)
	}
	if got, _ := users.FindByID(ctx, u.ID); got.FullName != "Renamed" {
		t.Fatal("update not persisted")
	}

	rt := &entity.RefreshToken{UserID: u.ID, TokenHash: "h-" + uuid.NewString(), ExpiresAt: time.Now().Add(time.Hour), CreatedAt: time.Now()}
	if err := tokens.Create(ctx, rt); err != nil || rt.ID.Version() != 7 {
		t.Fatalf("create token: %v (v%d)", err, rt.ID.Version())
	}
	if err := tokens.Revoke(ctx, rt.ID, time.Now()); err != nil {
		t.Fatal(err)
	}
	if err := tokens.Revoke(ctx, rt.ID, time.Now()); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("second revoke err = %v, want ErrUnauthorized", err)
	}
	got, err := tokens.FindByHash(ctx, rt.TokenHash)
	if err != nil || got.RevokedAt == nil || got.Usable(time.Now()) {
		t.Fatalf("revoked token: %+v %v", got, err)
	}
	if _, err := tokens.FindByHash(ctx, "nope"); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("err = %v", err)
	}

	// Biometrics & WeightLog persistence tests.
	if _, err := biometrics.FindByUserID(ctx, u.ID); !errors.Is(err, domain.ErrBiometricsNotFound) {
		t.Fatalf("expected ErrBiometricsNotFound, got %v", err)
	}
	if _, err := weights.FindLatestByUserID(ctx, u.ID); !errors.Is(err, domain.ErrWeightLogNotFound) {
		t.Fatalf("expected ErrWeightLogNotFound, got %v", err)
	}

	bio := &entity.UserBiometrics{
		UserID:        u.ID,
		BirthDate:     time.Date(1994, 6, 15, 0, 0, 0, 0, time.UTC),
		BiologicalSex: entity.BiologicalSexMale,
		HeightCm:      181.5,
		ActivityLevel: entity.ActivityLevelModerate,
		GoalType:      entity.GoalTypeLoseFat,
	}
	if err := biometrics.Upsert(ctx, bio); err != nil {
		t.Fatalf("biometrics initial upsert: %v", err)
	}
	if bio.ID.Version() != 7 {
		t.Fatalf("biometrics uuid version = %d, want 7", bio.ID.Version())
	}
	originalBioID := bio.ID

	bioUpdate := &entity.UserBiometrics{
		UserID:        u.ID,
		BirthDate:     time.Date(1994, 6, 15, 0, 0, 0, 0, time.UTC),
		BiologicalSex: entity.BiologicalSexMale,
		HeightCm:      182.0,
		ActivityLevel: entity.ActivityLevelActive,
		GoalType:      entity.GoalTypeGainMuscle,
	}
	if err := biometrics.Upsert(ctx, bioUpdate); err != nil {
		t.Fatalf("biometrics conflict upsert: %v", err)
	}
	if bioUpdate.ID != originalBioID || bioUpdate.HeightCm != 182.0 || bioUpdate.GoalType != entity.GoalTypeGainMuscle {
		t.Fatalf("conflict upsert mismatch: got %+v, original ID %s", bioUpdate, originalBioID)
	}

	baseTime := time.Now().UTC().Truncate(time.Second)
	w1 := &entity.WeightLog{UserID: u.ID, WeightKg: 84.0, RecordedAt: baseTime.Add(-24 * time.Hour)}
	w2 := &entity.WeightLog{UserID: u.ID, WeightKg: 82.8, RecordedAt: baseTime}
	if err := weights.Create(ctx, w1); err != nil || w1.ID.Version() != 7 {
		t.Fatalf("create w1: %v (v%d)", err, w1.ID.Version())
	}
	if err := weights.Create(ctx, w2); err != nil || w2.ID.Version() != 7 {
		t.Fatalf("create w2: %v (v%d)", err, w2.ID.Version())
	}

	latest, err := weights.FindLatestByUserID(ctx, u.ID)
	if err != nil || latest.ID != w2.ID || latest.WeightKg != 82.8 {
		t.Fatalf("latest weight mismatch: %+v, err=%v", latest, err)
	}

	page, err := weights.ListByUserID(ctx, u.ID, 10, 0)
	if err != nil || len(page) != 2 || page[0].ID != w2.ID || page[1].ID != w1.ID {
		t.Fatalf("weight list ordering mismatch: %+v, err=%v", page, err)
	}

	// MealLog & HydrationLog persistence tests.
	meals := repository.NewPostgresMealLogRepository(db)
	hydration := repository.NewPostgresHydrationLogRepository(db)

	dayStart := time.Date(baseTime.Year(), baseTime.Month(), baseTime.Day(), 0, 0, 0, 0, time.UTC)
	dayEnd := dayStart.Add(24 * time.Hour)

	meal1 := &entity.MealLog{
		UserID:   u.ID,
		MealType: entity.MealTypeBreakfast,
		Name:     "Avena con fruta",
		Source:   entity.MealSourceManual,
		Calories: 350,
		ProteinG: 14,
		CarbsG:   55,
		FatsG:    7,
		LoggedAt: dayStart.Add(8 * time.Hour),
	}
	meal2 := &entity.MealLog{
		UserID:   u.ID,
		MealType: entity.MealTypeLunch,
		Name:     "Pollo con arroz",
		Source:   entity.MealSourceAIPhoto,
		Calories: 580,
		ProteinG: 44,
		CarbsG:   62,
		FatsG:    14,
		LoggedAt: dayStart.Add(13 * time.Hour),
	}
	if err := meals.Create(ctx, meal1); err != nil || meal1.ID.Version() != 7 {
		t.Fatalf("create meal1: %v (v%d)", err, meal1.ID.Version())
	}
	if err := meals.Create(ctx, meal2); err != nil || meal2.ID.Version() != 7 {
		t.Fatalf("create meal2: %v (v%d)", err, meal2.ID.Version())
	}

	mealList, err := meals.ListByUserAndDateRange(ctx, u.ID, dayStart, dayEnd)
	if err != nil || len(mealList) != 2 || mealList[0].ID != meal2.ID || mealList[1].ID != meal1.ID {
		t.Fatalf("meal list ordering mismatch: %+v, err=%v", mealList, err)
	}

	// Scoped delete: wrong user returns ErrMealLogNotFound, owner succeeds.
	if err := meals.DeleteByIDAndUser(ctx, meal1.ID, uuid.New()); !errors.Is(err, domain.ErrMealLogNotFound) {
		t.Fatalf("expected ErrMealLogNotFound for wrong user, got %v", err)
	}
	if err := meals.DeleteByIDAndUser(ctx, meal1.ID, u.ID); err != nil {
		t.Fatalf("delete meal1: %v", err)
	}

	hyd1 := &entity.HydrationLog{UserID: u.ID, AmountMl: 250, LoggedAt: dayStart.Add(9 * time.Hour)}
	hyd2 := &entity.HydrationLog{UserID: u.ID, AmountMl: 500, LoggedAt: dayStart.Add(12 * time.Hour)}
	if err := hydration.Create(ctx, hyd1); err != nil || hyd1.ID.Version() != 7 {
		t.Fatalf("create hyd1: %v (v%d)", err, hyd1.ID.Version())
	}
	if err := hydration.Create(ctx, hyd2); err != nil || hyd2.ID.Version() != 7 {
		t.Fatalf("create hyd2: %v (v%d)", err, hyd2.ID.Version())
	}

	hydList, err := hydration.ListByUserAndDateRange(ctx, u.ID, dayStart, dayEnd)
	if err != nil || len(hydList) != 2 || hydList[0].ID != hyd2.ID || hydList[1].ID != hyd1.ID {
		t.Fatalf("hydration list ordering mismatch: %+v, err=%v", hydList, err)
	}

	// ActivityLog integration checks
	activities := repository.NewPostgresActivityLogRepository(db)
	act1 := &entity.ActivityLog{
		UserID:          u.ID,
		ActivityType:    entity.ActivityTypeStrength,
		Title:           "Leg Day",
		DurationMinutes: 60,
		CaloriesBurned:  420,
		PerformedAt:     dayStart.Add(10 * time.Hour),
	}
	act2 := &entity.ActivityLog{
		UserID:          u.ID,
		ActivityType:    entity.ActivityTypeCardio,
		Title:           "Evening Run",
		DurationMinutes: 30,
		CaloriesBurned:  310,
		PerformedAt:     dayStart.Add(18 * time.Hour),
	}
	if err := activities.Create(ctx, act1); err != nil || act1.ID.Version() != 7 {
		t.Fatalf("create act1: %v (v%d)", err, act1.ID.Version())
	}
	if err := activities.Create(ctx, act2); err != nil || act2.ID.Version() != 7 {
		t.Fatalf("create act2: %v (v%d)", err, act2.ID.Version())
	}
	actList, err := activities.ListByUserAndDateRange(ctx, u.ID, dayStart, dayEnd)
	if err != nil || len(actList) != 2 || actList[0].ID != act2.ID || actList[1].ID != act1.ID {
		t.Fatalf("activity list ordering mismatch: %+v, err=%v", actList, err)
	}
	if err := activities.DeleteByIDAndUser(ctx, act1.ID, uuid.New()); !errors.Is(err, domain.ErrActivityLogNotFound) {
		t.Fatalf("expected ErrActivityLogNotFound for wrong user, got %v", err)
	}
	if err := activities.DeleteByIDAndUser(ctx, act1.ID, u.ID); err != nil {
		t.Fatalf("delete act1: %v", err)
	}

	// Foods, FavoriteMeals, and WaterReminders integration checks.
	foods := repository.NewPostgresFoodRepository(db)
	catalogHits, err := foods.Search(ctx, u.ID, "arepa", 25)
	if err != nil || len(catalogHits) == 0 {
		t.Fatalf("expected seeded catalog hit for 'arepa', got %+v, err=%v", catalogHits, err)
	}
	customFood := &entity.Food{
		UserID:          &u.ID,
		Name:            "Batido casero IT",
		CaloriesPer100g: 110,
		ProteinPer100g:  12,
		CarbsPer100g:    10,
		FatPer100g:      2,
		Source:          entity.FoodSourceCustom,
	}
	if err := foods.Create(ctx, customFood); err != nil || customFood.ID.Version() != 7 {
		t.Fatalf("create custom food: %v (v%d)", err, customFood.ID.Version())
	}
	// Another user must NOT see u's custom food.
	otherUserHits, err := foods.Search(ctx, uuid.New(), "Batido casero IT", 25)
	if err != nil || len(otherUserHits) != 0 {
		t.Fatalf("custom food leaked to another user: %+v, err=%v", otherUserHits, err)
	}
	// SQL ILIKE wildcards must be escaped and return 0 matches.
	for _, wild := range []string{"%", "_"} {
		wildHits, err := foods.Search(ctx, u.ID, wild, 25)
		if err != nil || len(wildHits) != 0 {
			t.Fatalf("expected 0 hits for escaped wildcard %q, got %+v (err=%v)", wild, wildHits, err)
		}
	}

	favs := repository.NewPostgresFavoriteMealRepository(db)
	fav := &entity.FavoriteMeal{
		UserID:   u.ID,
		MealType: entity.MealTypeBreakfast,
		Name:     "Huevos con arepa",
		Calories: 380,
		ProteinG: 20,
		CarbsG:   42,
		FatsG:    14,
	}
	if err := favs.Create(ctx, fav); err != nil || fav.ID.Version() != 7 {
		t.Fatalf("create favorite meal: %v (v%d)", err, fav.ID.Version())
	}
	favList, err := favs.ListByUser(ctx, u.ID)
	if err != nil || len(favList) != 1 || favList[0].ID != fav.ID {
		t.Fatalf("list favorite meals mismatch: %+v, err=%v", favList, err)
	}
	if err := favs.DeleteByIDAndUser(ctx, fav.ID, uuid.New()); !errors.Is(err, domain.ErrFavoriteMealNotFound) {
		t.Fatalf("expected ErrFavoriteMealNotFound for wrong user, got %v", err)
	}
	if err := favs.DeleteByIDAndUser(ctx, fav.ID, u.ID); err != nil {
		t.Fatalf("delete favorite meal: %v", err)
	}

	reminders := repository.NewPostgresWaterReminderRepository(db)
	if _, err := reminders.FindByUserID(ctx, u.ID); !errors.Is(err, domain.ErrWaterReminderNotFound) {
		t.Fatalf("expected ErrWaterReminderNotFound, got %v", err)
	}
	rem := &entity.WaterReminder{
		UserID:          u.ID,
		StartMinute:     480,
		EndMinute:       1260,
		IntervalMinutes: 60,
		IsEnabled:       true,
	}
	if err := reminders.Upsert(ctx, rem); err != nil || rem.ID.Version() != 7 {
		t.Fatalf("upsert water reminder: %v (v%d)", err, rem.ID.Version())
	}
	origRemID := rem.ID
	rem.IntervalMinutes = 90
	if err := reminders.Upsert(ctx, rem); err != nil || rem.ID != origRemID {
		t.Fatalf("second upsert changed ID or failed: orig=%v got=%v err=%v", origRemID, rem.ID, err)
	}

	// Exercises, weekly routines, workout sessions/sets/history & spinning sessions persistence tests.
	exercises := repository.NewPostgresExerciseRepository(db)
	allCatalog, err := exercises.Search(ctx, u.ID, nil, "", 50)
	if err != nil || len(allCatalog) < 18 {
		t.Fatalf("expected seeded exercises >= 18, got %d (err=%v)", len(allCatalog), err)
	}
	chestGroup := entity.MuscleGroupChest
	chestCatalog, err := exercises.Search(ctx, u.ID, &chestGroup, "", 50)
	if err != nil || len(chestCatalog) < 2 {
		t.Fatalf("expected chest exercises >= 2, got %d (err=%v)", len(chestCatalog), err)
	}
	for _, wild := range []string{"%", "_"} {
		wildEx, err := exercises.Search(ctx, u.ID, nil, wild, 25)
		if err != nil || len(wildEx) != 0 {
			t.Fatalf("expected 0 hits for escaped wildcard %q, got %+v (err=%v)", wild, wildEx, err)
		}
	}

	customEx := &entity.Exercise{
		UserID:      &u.ID,
		Name:        "Press IT personalizado",
		MuscleGroup: entity.MuscleGroupChest,
	}
	if err := exercises.Create(ctx, customEx); err != nil || customEx.ID.Version() != 7 {
		t.Fatalf("create custom exercise: %v (v%d)", err, customEx.ID.Version())
	}
	foreignAcc, err := exercises.FindAccessibleByIDs(ctx, uuid.New(), []uuid.UUID{customEx.ID})
	if err != nil || len(foreignAcc) != 0 {
		t.Fatalf("custom exercise leaked to another user: %+v, err=%v", foreignAcc, err)
	}

	routines := repository.NewPostgresRoutineRepository(db)
	dayPlan := &entity.WeeklyRoutine{
		UserID:               u.ID,
		Weekday:              1,
		Title:                "Empuje IT",
		IncludeDailySpinning: true,
		Exercises: []entity.RoutineExercise{
			{
				ExerciseID:  chestCatalog[0].ID,
				SortOrder:   0,
				TargetSets:  4,
				TargetReps:  "8-10",
				RestSeconds: 90,
			},
		},
	}
	if err := routines.ReplaceDay(ctx, dayPlan); err != nil || dayPlan.ID.Version() != 7 || len(dayPlan.Exercises) != 1 {
		t.Fatalf("replace routine day: %+v, err=%v", dayPlan, err)
	}
	userRoutines, err := routines.ListByUser(ctx, u.ID)
	if err != nil || len(userRoutines) != 1 {
		t.Fatalf("list routines: %+v, err=%v", userRoutines, err)
	}

	workouts := repository.NewPostgresWorkoutRepository(db)
	sess := &entity.WorkoutSession{
		UserID:    u.ID,
		RoutineID: &dayPlan.ID,
		Title:     "Sesión IT",
		StartedAt: time.Now().UTC(),
	}
	if err := workouts.CreateSession(ctx, sess); err != nil || sess.ID.Version() != 7 {
		t.Fatalf("create workout session: %v (v%d)", err, sess.ID.Version())
	}
	if err := workouts.AddSet(ctx, uuid.New(), &entity.WorkoutSet{
		SessionID:   sess.ID,
		ExerciseID:  chestCatalog[0].ID,
		SetNumber:   1,
		Reps:        10,
		WeightValue: 60,
		WeightUnit:  entity.WeightUnitKg,
		LoggedAt:    time.Now().UTC(),
	}); !errors.Is(err, domain.ErrWorkoutSessionNotFound) {
		t.Fatalf("expected ErrWorkoutSessionNotFound for foreign user, got %v", err)
	}
	wSet := &entity.WorkoutSet{
		SessionID:   sess.ID,
		ExerciseID:  chestCatalog[0].ID,
		SetNumber:   1,
		Reps:        10,
		WeightValue: 60,
		WeightUnit:  entity.WeightUnitKg,
		LoggedAt:    time.Now().UTC(),
	}
	if err := workouts.AddSet(ctx, u.ID, wSet); err != nil || wSet.ID.Version() != 7 {
		t.Fatalf("add workout set: %v (v%d)", err, wSet.ID.Version())
	}
	hist, err := workouts.ListExerciseHistory(ctx, u.ID, chestCatalog[0].ID, 10)
	if err != nil || len(hist) != 1 {
		t.Fatalf("exercise history: %+v, err=%v", hist, err)
	}
	foreignHist, err := workouts.ListExerciseHistory(ctx, uuid.New(), chestCatalog[0].ID, 10)
	if err != nil || len(foreignHist) != 0 {
		t.Fatalf("exercise history leaked: %+v, err=%v", foreignHist, err)
	}
	if _, err := workouts.FinishSession(ctx, sess.ID, u.ID, time.Now().UTC(), nil); err != nil {
		t.Fatalf("finish workout session: %v", err)
	}

	spinning := repository.NewPostgresSpinningRepository(db)
	spin := &entity.SpinningSession{
		UserID:          u.ID,
		DurationMinutes: 35,
		ResistanceLevel: 6,
		CaloriesBurned:  320.5,
		PerformedAt:     time.Now().UTC(),
	}
	if err := spinning.Create(ctx, spin); err != nil || spin.ID.Version() != 7 {
		t.Fatalf("create spinning session: %v (v%d)", err, spin.ID.Version())
	}
	spinList, err := spinning.ListByUserAndDateRange(ctx, u.ID, time.Now().UTC().Add(-time.Hour), time.Now().UTC().Add(time.Hour))
	if err != nil || len(spinList) != 1 {
		t.Fatalf("list spinning sessions: %+v, err=%v", spinList, err)
	}

	// Health daily metrics: upsert, idempotent update, range listing, and User A vs User B isolation.
	healthRepo := repository.NewPostgresHealthMetricsRepository(db)
	hr := 68
	sleep := 420
	metricDate := time.Now().UTC().Format("2006-01-02")
	batch := []entity.HealthDailyMetric{
		{
			UserID:         u.ID,
			MetricDate:     metricDate,
			Steps:          8500,
			ActiveCalories: 410.5,
			AvgHeartRate:   &hr,
			SleepMinutes:   &sleep,
			SourceApp:      "health_connect",
		},
	}
	if err := healthRepo.UpsertBatch(ctx, batch); err != nil {
		t.Fatalf("upsert health metrics: %v", err)
	}
	if batch[0].ID.Version() != 7 {
		t.Fatalf("expected UUIDv7 for health metric, got v%d", batch[0].ID.Version())
	}
	originalID := batch[0].ID

	// Idempotent upsert for the same (user_id, metric_date) updates values and preserves original ID.
	hrUpdated := 72
	batch[0].Steps = 10250
	batch[0].AvgHeartRate = &hrUpdated
	if err := healthRepo.UpsertBatch(ctx, batch); err != nil {
		t.Fatalf("idempotent upsert health metrics: %v", err)
	}
	if batch[0].ID != originalID || batch[0].Steps != 10250 {
		t.Fatalf("expected idempotent update preserving ID=%s with steps=10250, got %+v", originalID, batch[0])
	}

	fetched, err := healthRepo.FindByUserAndDate(ctx, u.ID, metricDate)
	if err != nil || fetched.Steps != 10250 || fetched.AvgHeartRate == nil || *fetched.AvgHeartRate != 72 {
		t.Fatalf("find health metric: %+v, err=%v", fetched, err)
	}

	// User B isolation: another user cannot read User A's synced health metric.
	userB := &entity.User{
		Email:        "it-b-" + uuid.NewString() + "@fitcore.dev",
		FullName:     "Integration User B",
		AuthProvider: "google",
	}
	if err := users.Create(ctx, userB); err != nil {
		t.Fatalf("create userB: %v", err)
	}
	t.Cleanup(func() {
		db.Exec("DELETE FROM users WHERE id = ?", userB.ID)
	})
	if _, err := healthRepo.FindByUserAndDate(ctx, userB.ID, metricDate); !errors.Is(err, domain.ErrHealthMetricNotFound) {
		t.Fatalf("expected ErrHealthMetricNotFound for User B, got %v", err)
	}
	userBList, err := healthRepo.ListByUserAndDateRange(ctx, userB.ID, metricDate, metricDate)
	if err != nil || len(userBList) != 0 {
		t.Fatalf("expected empty health metrics for User B, got %+v, err=%v", userBList, err)
	}
}
