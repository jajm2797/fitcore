package repository

import (
	"context"
	"errors"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var (
	_ domainrepo.ExerciseRepository = (*PostgresExerciseRepository)(nil)
	_ domainrepo.RoutineRepository  = (*PostgresRoutineRepository)(nil)
	_ domainrepo.WorkoutRepository  = (*PostgresWorkoutRepository)(nil)
	_ domainrepo.SpinningRepository = (*PostgresSpinningRepository)(nil)
)

// PostgresExerciseRepository implements repository.ExerciseRepository using GORM.
type PostgresExerciseRepository struct {
	db *gorm.DB
}

// NewPostgresExerciseRepository constructs a PostgresExerciseRepository.
func NewPostgresExerciseRepository(db *gorm.DB) *PostgresExerciseRepository {
	return &PostgresExerciseRepository{db: db}
}

// Search returns global catalog exercises (user_id IS NULL) and custom exercises owned by userID.
func (r *PostgresExerciseRepository) Search(
	ctx context.Context,
	userID uuid.UUID,
	muscleGroup *entity.MuscleGroup,
	query string,
	limit int,
) ([]entity.Exercise, error) {
	tx := r.db.WithContext(ctx).
		Where("(user_id IS NULL OR user_id = ?)", userID)

	if muscleGroup != nil {
		tx = tx.Where("muscle_group = ?", string(*muscleGroup))
	}

	trimmed := strings.TrimSpace(query)
	if trimmed != "" {
		pattern := "%" + ilikeEscaper.Replace(trimmed) + "%"
		tx = tx.Where("name ILIKE ? ESCAPE '\\'", pattern)
	}

	var rows []model.ExerciseModel
	if err := tx.Order("muscle_group ASC, name ASC").Limit(limit).Find(&rows).Error; err != nil {
		return nil, err
	}

	out := make([]entity.Exercise, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// Create inserts a custom exercise and updates the domain entity with generated ID and timestamp.
func (r *PostgresExerciseRepository) Create(ctx context.Context, ex *entity.Exercise) error {
	m := model.ExerciseFromDomain(ex)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*ex = *m.ToDomain()
	return nil
}

// FindAccessibleByIDs returns a map of exercises from ids that are either global or owned by userID.
func (r *PostgresExerciseRepository) FindAccessibleByIDs(
	ctx context.Context,
	userID uuid.UUID,
	ids []uuid.UUID,
) (map[uuid.UUID]entity.Exercise, error) {
	if len(ids) == 0 {
		return map[uuid.UUID]entity.Exercise{}, nil
	}
	var rows []model.ExerciseModel
	err := r.db.WithContext(ctx).
		Where("id IN ? AND (user_id IS NULL OR user_id = ?)", ids, userID).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make(map[uuid.UUID]entity.Exercise, len(rows))
	for _, row := range rows {
		out[row.ID] = *row.ToDomain()
	}
	return out, nil
}

// PostgresRoutineRepository implements repository.RoutineRepository using GORM.
type PostgresRoutineRepository struct {
	db *gorm.DB
}

// NewPostgresRoutineRepository constructs a PostgresRoutineRepository.
func NewPostgresRoutineRepository(db *gorm.DB) *PostgresRoutineRepository {
	return &PostgresRoutineRepository{db: db}
}

// ListByUser returns all weekly routines belonging to userID ordered by weekday ASC.
func (r *PostgresRoutineRepository) ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.WeeklyRoutine, error) {
	var rows []model.WeeklyRoutineModel
	err := r.db.WithContext(ctx).
		Preload("Exercises", func(db *gorm.DB) *gorm.DB {
			return db.Order("sort_order ASC")
		}).
		Preload("Exercises.Exercise").
		Where("user_id = ?", userID).
		Order("weekday ASC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}

	out := make([]entity.WeeklyRoutine, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// FindByUserAndWeekday returns the routine for a specific user and weekday.
func (r *PostgresRoutineRepository) FindByUserAndWeekday(ctx context.Context, userID uuid.UUID, weekday int) (*entity.WeeklyRoutine, error) {
	var row model.WeeklyRoutineModel
	err := r.db.WithContext(ctx).
		Preload("Exercises", func(db *gorm.DB) *gorm.DB {
			return db.Order("sort_order ASC")
		}).
		Preload("Exercises.Exercise").
		Where("user_id = ? AND weekday = ?", userID, weekday).
		First(&row).Error
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, domain.ErrRoutineNotFound
		}
		return nil, err
	}
	return row.ToDomain(), nil
}

// ReplaceDay atomically upserts the routine day and replaces its exercise list in a single transaction.
func (r *PostgresRoutineRepository) ReplaceDay(ctx context.Context, routine *entity.WeeklyRoutine) error {
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var existing model.WeeklyRoutineModel
		err := tx.Where("user_id = ? AND weekday = ?", routine.UserID, routine.Weekday).First(&existing).Error
		if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		var routineID uuid.UUID
		now := time.Now().UTC()
		if errors.Is(err, gorm.ErrRecordNotFound) {
			rec := model.WeeklyRoutineModel{
				UserID:               routine.UserID,
				Weekday:              routine.Weekday,
				Title:                routine.Title,
				IncludeDailySpinning: routine.IncludeDailySpinning,
				UpdatedAt:            now,
			}
			if err := tx.Create(&rec).Error; err != nil {
				return err
			}
			routineID = rec.ID
		} else {
			routineID = existing.ID
			if err := tx.Model(&model.WeeklyRoutineModel{}).
				Where("id = ?", routineID).
				Updates(map[string]any{
					"title":                  routine.Title,
					"include_daily_spinning": routine.IncludeDailySpinning,
					"updated_at":             now,
				}).Error; err != nil {
				return err
			}
		}

		if err := tx.Where("routine_id = ?", routineID).Delete(&model.RoutineExerciseModel{}).Error; err != nil {
			return err
		}

		if len(routine.Exercises) > 0 {
			slots := make([]model.RoutineExerciseModel, 0, len(routine.Exercises))
			for _, item := range routine.Exercises {
				slots = append(slots, model.RoutineExerciseModel{
					RoutineID:   routineID,
					ExerciseID:  item.ExerciseID,
					SortOrder:   item.SortOrder,
					TargetSets:  item.TargetSets,
					TargetReps:  item.TargetReps,
					RestSeconds: item.RestSeconds,
				})
			}
			if err := tx.Create(&slots).Error; err != nil {
				return err
			}
		}

		var loaded model.WeeklyRoutineModel
		if err := tx.
			Preload("Exercises", func(db *gorm.DB) *gorm.DB {
				return db.Order("sort_order ASC")
			}).
			Preload("Exercises.Exercise").
			Where("id = ?", routineID).
			First(&loaded).Error; err != nil {
			return err
		}
		*routine = *loaded.ToDomain()
		return nil
	})
}

// PostgresWorkoutRepository implements repository.WorkoutRepository using GORM.
type PostgresWorkoutRepository struct {
	db *gorm.DB
}

// NewPostgresWorkoutRepository constructs a PostgresWorkoutRepository.
func NewPostgresWorkoutRepository(db *gorm.DB) *PostgresWorkoutRepository {
	return &PostgresWorkoutRepository{db: db}
}

// CreateSession inserts a new workout session.
func (r *PostgresWorkoutRepository) CreateSession(ctx context.Context, session *entity.WorkoutSession) error {
	m := model.WorkoutSessionFromDomain(session)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*session = *m.ToDomain()
	return nil
}

// FindSessionByIDAndUser returns a workout session scoped to userID.
func (r *PostgresWorkoutRepository) FindSessionByIDAndUser(ctx context.Context, sessionID, userID uuid.UUID) (*entity.WorkoutSession, error) {
	var row model.WorkoutSessionModel
	err := r.db.WithContext(ctx).
		Preload("Sets", func(db *gorm.DB) *gorm.DB {
			return db.Order("logged_at ASC, set_number ASC")
		}).
		Where("id = ? AND user_id = ?", sessionID, userID).
		First(&row).Error
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, domain.ErrWorkoutSessionNotFound
		}
		return nil, err
	}
	return row.ToDomain(), nil
}

// AddSet verifies session ownership and active status, then inserts the set.
func (r *PostgresWorkoutRepository) AddSet(ctx context.Context, userID uuid.UUID, set *entity.WorkoutSet) error {
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var session model.WorkoutSessionModel
		err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("id = ? AND user_id = ?", set.SessionID, userID).
			First(&session).Error
		if err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return domain.ErrWorkoutSessionNotFound
			}
			return err
		}
		if session.FinishedAt != nil {
			return domain.ErrWorkoutSessionFinished
		}

		m := model.WorkoutSetFromDomain(set)
		if err := tx.Create(&m).Error; err != nil {
			return err
		}
		*set = *m.ToDomain()
		return nil
	})
}

// FinishSession marks a user-owned session as finished.
func (r *PostgresWorkoutRepository) FinishSession(
	ctx context.Context,
	sessionID, userID uuid.UUID,
	finishedAt time.Time,
	notes *string,
) (*entity.WorkoutSession, error) {
	var session model.WorkoutSessionModel
	err := r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("id = ? AND user_id = ?", sessionID, userID).
			First(&session).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return domain.ErrWorkoutSessionNotFound
			}
			return err
		}
		if session.FinishedAt != nil {
			return domain.ErrWorkoutSessionFinished
		}
		updates := map[string]any{"finished_at": finishedAt}
		if notes != nil {
			updates["notes"] = notes
		}
		if err := tx.Model(&model.WorkoutSessionModel{}).
			Where("id = ? AND user_id = ?", sessionID, userID).
			Updates(updates).Error; err != nil {
			return err
		}
		return tx.Preload("Sets", func(db *gorm.DB) *gorm.DB {
			return db.Order("logged_at ASC, set_number ASC")
		}).Where("id = ?", sessionID).First(&session).Error
	})
	if err != nil {
		return nil, err
	}
	return session.ToDomain(), nil
}

// ListExerciseHistory returns recent sets for exerciseID strictly scoped to userID.
func (r *PostgresWorkoutRepository) ListExerciseHistory(
	ctx context.Context,
	userID, exerciseID uuid.UUID,
	limit int,
) ([]entity.WorkoutSet, error) {
	var rows []model.WorkoutSetModel
	err := r.db.WithContext(ctx).
		Table("workout_sets").
		Joins("JOIN workout_sessions ON workout_sessions.id = workout_sets.session_id").
		Where("workout_sessions.user_id = ? AND workout_sets.exercise_id = ?", userID, exerciseID).
		Order("workout_sets.logged_at DESC, workout_sets.set_number DESC").
		Limit(limit).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}

	out := make([]entity.WorkoutSet, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// ListFinishedByUserAndDateRange returns completed workout sessions for userID within [startUTC, endUTC).
func (r *PostgresWorkoutRepository) ListFinishedByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	startUTC, endUTC time.Time,
) ([]entity.WorkoutSession, error) {
	var rows []model.WorkoutSessionModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND finished_at IS NOT NULL AND started_at >= ? AND started_at < ?", userID, startUTC, endUTC).
		Order("started_at ASC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.WorkoutSession, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// PostgresSpinningRepository implements repository.SpinningRepository using GORM.
type PostgresSpinningRepository struct {
	db *gorm.DB
}

// NewPostgresSpinningRepository constructs a PostgresSpinningRepository.
func NewPostgresSpinningRepository(db *gorm.DB) *PostgresSpinningRepository {
	return &PostgresSpinningRepository{db: db}
}

// Create inserts a new spinning session.
func (r *PostgresSpinningRepository) Create(ctx context.Context, session *entity.SpinningSession) error {
	m := model.SpinningSessionFromDomain(session)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*session = *m.ToDomain()
	return nil
}

// ListByUserAndDateRange returns spinning sessions for userID in [startUTC, endUTC) ordered by performed_at DESC.
func (r *PostgresSpinningRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	startUTC, endUTC time.Time,
) ([]entity.SpinningSession, error) {
	var rows []model.SpinningSessionModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND performed_at >= ? AND performed_at < ?", userID, startUTC, endUTC).
		Order("performed_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}

	out := make([]entity.SpinningSession, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}
