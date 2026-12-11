package repository

import (
	"context"
	"errors"

	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	domrepo "github.com/jajm2797/fitcore/backend/internal/domain/repository"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/model"
)

// PostgresUserRepository implementa repository.UserRepository con GORM.
type PostgresUserRepository struct{ db *gorm.DB }

var _ domrepo.UserRepository = (*PostgresUserRepository)(nil)

func NewPostgresUserRepository(db *gorm.DB) *PostgresUserRepository {
	return &PostgresUserRepository{db: db}
}

func (r *PostgresUserRepository) FindByID(ctx context.Context, id uuid.UUID) (*entity.User, error) {
	return r.findOne(ctx, "id = ?", id)
}

func (r *PostgresUserRepository) FindByEmail(ctx context.Context, email string) (*entity.User, error) {
	return r.findOne(ctx, "email = ?", email)
}

func (r *PostgresUserRepository) FindByGoogleSub(ctx context.Context, sub string) (*entity.User, error) {
	return r.findOne(ctx, "google_sub = ?", sub)
}

func (r *PostgresUserRepository) findOne(ctx context.Context, query string, arg any) (*entity.User, error) {
	var m model.UserModel
	err := r.db.WithContext(ctx).Where(query, arg).First(&m).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, domain.ErrUserNotFound
	}
	if err != nil {
		return nil, err
	}
	return m.ToDomain(), nil
}

// Create inserta el usuario; si la entidad no trae ID, BeforeCreate genera un UUIDv7.
func (r *PostgresUserRepository) Create(ctx context.Context, u *entity.User) error {
	m := model.UserFromDomain(u)
	if err := r.db.WithContext(ctx).Create(&m).Error; err != nil {
		return err
	}
	*u = *m.ToDomain()
	return nil
}

func (r *PostgresUserRepository) Update(ctx context.Context, u *entity.User) error {
	res := r.db.WithContext(ctx).Model(&model.UserModel{}).Where("id = ?", u.ID).
		Updates(map[string]any{
			"email":         u.Email,
			"full_name":     u.FullName,
			"avatar_url":    u.AvatarURL,
			"auth_provider": string(u.AuthProvider),
			"google_sub":    u.GoogleSub,
		})
	if res.Error != nil {
		return res.Error
	}
	if res.RowsAffected == 0 {
		return domain.ErrUserNotFound
	}
	return nil
}
