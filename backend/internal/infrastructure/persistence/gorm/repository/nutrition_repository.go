package repository

import (
	"context"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var (
	_ domainrepo.MealLogRepository      = (*PostgresMealLogRepository)(nil)
	_ domainrepo.FrequentFoodRepository = (*PostgresMealLogRepository)(nil)
	_ domainrepo.HydrationLogRepository = (*PostgresHydrationLogRepository)(nil)
)

var gramsHintRegex = regexp.MustCompile(`(?i)(\d+(?:[.,]\d+)?)\s*g\b`)

// PostgresMealLogRepository implements repository.MealLogRepository using GORM.
type PostgresMealLogRepository struct {
	db *gorm.DB
}

// NewPostgresMealLogRepository constructs a PostgresMealLogRepository.
func NewPostgresMealLogRepository(db *gorm.DB) *PostgresMealLogRepository {
	return &PostgresMealLogRepository{db: db}
}

// Create inserts a new meal log and updates the domain entity with generated ID and timestamps.
func (r *PostgresMealLogRepository) Create(ctx context.Context, entry *entity.MealLog) error {
	m := model.MealLogFromDomain(entry)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*entry = *m.ToDomain()
	return nil
}

// CreateBatch inserts all meal logs inside a single atomic database transaction.
func (r *PostgresMealLogRepository) CreateBatch(ctx context.Context, entries []entity.MealLog) error {
	if len(entries) == 0 {
		return nil
	}
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		for i := range entries {
			m := model.MealLogFromDomain(&entries[i])
			if err := tx.Create(&m).Error; err != nil {
				return err
			}
			entries[i] = *m.ToDomain()
		}
		return nil
	})
}

// ListByUserAndDateRange returns meal logs for userID within [start, end), ordered by logged_at DESC.
func (r *PostgresMealLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.MealLog, error) {
	var rows []model.MealLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND logged_at >= ? AND logged_at < ?", userID, start, end).
		Order("logged_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.MealLog, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// DeleteByIDAndUser deletes a meal log scoped to userID, returning ErrMealLogNotFound if none matched.
func (r *PostgresMealLogRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.MealLogModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrMealLogNotFound
	}
	return nil
}

type frequentFoodRow struct {
	Name     string
	MealType string
	Calories float64
	ProteinG float64
	CarbsG   float64
	FatsG    float64
	Notes    *string
	LoggedAt time.Time
	LogCount int
}

// ListFrequentByUser returns the user's top frequently/recently logged foods for one-tap logging.
func (r *PostgresMealLogRepository) ListFrequentByUser(
	ctx context.Context,
	userID uuid.UUID,
	limit int,
) ([]entity.FrequentFood, error) {
	if limit <= 0 {
		limit = 10
	}
	var rows []frequentFoodRow
	query := `
		WITH ranked AS (
			SELECT
				name,
				meal_type,
				calories,
				protein_g,
				carbs_g,
				fats_g,
				notes,
				logged_at,
				ROW_NUMBER() OVER (PARTITION BY LOWER(BTRIM(name)) ORDER BY logged_at DESC, created_at DESC) AS rn,
				COUNT(*) OVER (PARTITION BY LOWER(BTRIM(name))) AS log_count
			FROM meal_logs
			WHERE user_id = ?
		)
		SELECT name, meal_type, calories, protein_g, carbs_g, fats_g, notes, logged_at, log_count
		FROM ranked
		WHERE rn = 1
		ORDER BY log_count DESC, logged_at DESC
		LIMIT ?`
	if err := r.db.WithContext(ctx).Raw(query, userID, limit).Scan(&rows).Error; err != nil {
		return nil, err
	}

	out := make([]entity.FrequentFood, 0, len(rows))
	for _, row := range rows {
		servingLabel, lastGrams := extractServingFromNotes(row.Notes)
		out = append(out, entity.FrequentFood{
			Name:         row.Name,
			MealType:     entity.MealType(row.MealType),
			Calories:     row.Calories,
			ProteinG:     row.ProteinG,
			CarbsG:       row.CarbsG,
			FatsG:        row.FatsG,
			ServingLabel: servingLabel,
			LastGrams:    lastGrams,
			LogCount:     row.LogCount,
			LastLoggedAt: row.LoggedAt,
		})
	}
	return out, nil
}

func extractServingFromNotes(notes *string) (*string, *float64) {
	if notes == nil {
		return nil, nil
	}
	trimmed := strings.TrimSpace(*notes)
	if trimmed == "" {
		return nil, nil
	}
	matches := gramsHintRegex.FindStringSubmatch(trimmed)
	if len(matches) == 2 {
		valStr := strings.ReplaceAll(matches[1], ",", ".")
		if g, err := strconv.ParseFloat(valStr, 64); err == nil && g > 0 && g <= entity.MaxPortionGrams {
			label := matches[0]
			return &label, &g
		}
	}
	return nil, nil
}

// PostgresHydrationLogRepository implements repository.HydrationLogRepository using GORM.
type PostgresHydrationLogRepository struct {
	db *gorm.DB
}

// NewPostgresHydrationLogRepository constructs a PostgresHydrationLogRepository.
func NewPostgresHydrationLogRepository(db *gorm.DB) *PostgresHydrationLogRepository {
	return &PostgresHydrationLogRepository{db: db}
}

// Create inserts a new hydration log and updates the domain entity with generated ID and timestamps.
func (r *PostgresHydrationLogRepository) Create(ctx context.Context, entry *entity.HydrationLog) error {
	m := model.HydrationLogFromDomain(entry)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*entry = *m.ToDomain()
	return nil
}

// ListByUserAndDateRange returns hydration logs for userID within [start, end), ordered by logged_at DESC.
func (r *PostgresHydrationLogRepository) ListByUserAndDateRange(
	ctx context.Context,
	userID uuid.UUID,
	start, end time.Time,
) ([]entity.HydrationLog, error) {
	var rows []model.HydrationLogModel
	err := r.db.WithContext(ctx).
		Where("user_id = ? AND logged_at >= ? AND logged_at < ?", userID, start, end).
		Order("logged_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.HydrationLog, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}
