package repository

import (
	"context"
	"strings"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domainrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

var (
	_ domainrepo.FoodRepository         = (*PostgresFoodRepository)(nil)
	_ domainrepo.FavoriteMealRepository = (*PostgresFavoriteMealRepository)(nil)
)

var ilikeEscaper = strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`)

// PostgresFoodRepository implements repository.FoodRepository using GORM.
type PostgresFoodRepository struct {
	db *gorm.DB
}

// NewPostgresFoodRepository constructs a PostgresFoodRepository.
func NewPostgresFoodRepository(db *gorm.DB) *PostgresFoodRepository {
	return &PostgresFoodRepository{db: db}
}

// Search returns global catalog foods (user_id IS NULL) and custom foods owned by userID matching query.
func (r *PostgresFoodRepository) Search(ctx context.Context, userID uuid.UUID, query string, limit int) ([]entity.Food, error) {
	tx := r.db.WithContext(ctx).
		Where("(user_id IS NULL OR user_id = ?)", userID)

	trimmed := strings.TrimSpace(query)
	if trimmed != "" {
		pattern := "%" + ilikeEscaper.Replace(trimmed) + "%"
		tx = tx.Where("(name ILIKE ? ESCAPE '\\' OR COALESCE(brand, '') ILIKE ? ESCAPE '\\')", pattern, pattern)
	}

	var rows []model.FoodModel
	err := tx.
		Order("is_favorite DESC, name ASC").
		Limit(limit).
		Find(&rows).Error
	if err != nil {
		return nil, err
	}

	out := make([]entity.Food, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// Create inserts a new food item and updates the domain entity with generated ID and timestamps.
func (r *PostgresFoodRepository) Create(ctx context.Context, food *entity.Food) error {
	m := model.FoodFromDomain(food)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*food = *m.ToDomain()
	return nil
}

// PostgresFavoriteMealRepository implements repository.FavoriteMealRepository using GORM.
type PostgresFavoriteMealRepository struct {
	db *gorm.DB
}

// NewPostgresFavoriteMealRepository constructs a PostgresFavoriteMealRepository.
func NewPostgresFavoriteMealRepository(db *gorm.DB) *PostgresFavoriteMealRepository {
	return &PostgresFavoriteMealRepository{db: db}
}

// ListByUser returns favorite meals belonging to userID ordered by created_at DESC.
func (r *PostgresFavoriteMealRepository) ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.FavoriteMeal, error) {
	var rows []model.FavoriteMealModel
	err := r.db.WithContext(ctx).
		Where("user_id = ?", userID).
		Order("created_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}

	out := make([]entity.FavoriteMeal, 0, len(rows))
	for _, row := range rows {
		out = append(out, *row.ToDomain())
	}
	return out, nil
}

// Create inserts a new favorite meal and updates the domain entity with generated ID and timestamps.
func (r *PostgresFavoriteMealRepository) Create(ctx context.Context, fav *entity.FavoriteMeal) error {
	m := model.FavoriteMealFromDomain(fav)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*fav = *m.ToDomain()
	return nil
}

// DeleteByIDAndUser deletes a favorite meal scoped to userID, returning ErrFavoriteMealNotFound if none matched.
func (r *PostgresFavoriteMealRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.FavoriteMealModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrFavoriteMealNotFound
	}
	return nil
}
