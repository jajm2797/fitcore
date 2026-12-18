package repository

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

// PostgresRecipeRepository implements repository.RecipeRepository using GORM and PostgreSQL.
type PostgresRecipeRepository struct {
	db *gorm.DB
}

// NewPostgresRecipeRepository constructs a PostgresRecipeRepository.
func NewPostgresRecipeRepository(db *gorm.DB) *PostgresRecipeRepository {
	return &PostgresRecipeRepository{db: db}
}

// Create persists a new Recipe with its ingredients inside a transaction.
func (r *PostgresRecipeRepository) Create(ctx context.Context, recipe *entity.Recipe) error {
	now := time.Now().UTC()
	if recipe.CreatedAt.IsZero() {
		recipe.CreatedAt = now
	}
	if recipe.UpdatedAt.IsZero() {
		recipe.UpdatedAt = now
	}
	m := model.RecipeFromDomain(recipe)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*recipe = m.ToDomain()
	return nil
}

// ListByUser returns all recipes owned by userID ordered by created_at DESC.
func (r *PostgresRecipeRepository) ListByUser(ctx context.Context, userID uuid.UUID) ([]entity.Recipe, error) {
	var rows []model.RecipeModel
	err := r.db.WithContext(ctx).
		Preload("Ingredients", func(db *gorm.DB) *gorm.DB {
			return db.Order("sort_order ASC")
		}).
		Where("user_id = ?", userID).
		Order("created_at DESC").
		Find(&rows).Error
	if err != nil {
		return nil, err
	}
	out := make([]entity.Recipe, 0, len(rows))
	for _, row := range rows {
		out = append(out, row.ToDomain())
	}
	return out, nil
}

// GetByIDAndUser returns a single recipe if owned by userID, or domain.ErrRecipeNotFound.
func (r *PostgresRecipeRepository) GetByIDAndUser(ctx context.Context, id, userID uuid.UUID) (*entity.Recipe, error) {
	var row model.RecipeModel
	err := r.db.WithContext(ctx).
		Preload("Ingredients", func(db *gorm.DB) *gorm.DB {
			return db.Order("sort_order ASC")
		}).
		Where("id = ? AND user_id = ?", id, userID).
		First(&row).Error
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, domain.ErrRecipeNotFound
		}
		return nil, err
	}
	out := row.ToDomain()
	return &out, nil
}

// Update replaces a recipe's metadata and ingredients atomically if owned by recipe.UserID.
func (r *PostgresRecipeRepository) Update(ctx context.Context, recipe *entity.Recipe) error {
	now := time.Now().UTC()
	return r.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var existing model.RecipeModel
		err := tx.Where("id = ? AND user_id = ?", recipe.ID, recipe.UserID).First(&existing).Error
		if err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return domain.ErrRecipeNotFound
			}
			return err
		}

		if err := tx.Model(&existing).Updates(map[string]any{
			"name":       recipe.Name,
			"servings":   recipe.Servings,
			"updated_at": now,
		}).Error; err != nil {
			return err
		}

		if err := tx.Where("recipe_id = ?", recipe.ID).Delete(&model.RecipeIngredientModel{}).Error; err != nil {
			return err
		}

		newIngredients := make([]model.RecipeIngredientModel, 0, len(recipe.Ingredients))
		for idx, ing := range recipe.Ingredients {
			newIngredients = append(newIngredients, model.RecipeIngredientModel{
				PrimaryKey: model.PrimaryKey{ID: ing.ID},
				RecipeID:   recipe.ID,
				Name:       ing.Name,
				Grams:      ing.Grams,
				Kcal:       ing.Kcal,
				ProteinG:   ing.ProteinG,
				CarbsG:     ing.CarbsG,
				FatG:       ing.FatG,
				SortOrder:  idx,
			})
		}
		if len(newIngredients) > 0 {
			if err := tx.Create(&newIngredients).Error; err != nil {
				return err
			}
		}

		var reloaded model.RecipeModel
		if err := tx.Preload("Ingredients", func(db *gorm.DB) *gorm.DB {
			return db.Order("sort_order ASC")
		}).Where("id = ?", recipe.ID).First(&reloaded).Error; err != nil {
			return err
		}
		*recipe = reloaded.ToDomain()
		return nil
	})
}

// DeleteByIDAndUser removes a recipe owned by userID, returning domain.ErrRecipeNotFound if absent.
func (r *PostgresRecipeRepository) DeleteByIDAndUser(ctx context.Context, id, userID uuid.UUID) error {
	res := r.db.WithContext(ctx).
		Where("id = ? AND user_id = ?", id, userID).
		Delete(&model.RecipeModel{})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrRecipeNotFound
	}
	return nil
}
