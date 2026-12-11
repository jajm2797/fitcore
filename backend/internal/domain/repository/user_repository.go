// Package repository define los puertos de persistencia del dominio.
package repository

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// UserRepository devuelve domain.ErrUserNotFound cuando no hay coincidencia.
type UserRepository interface {
	FindByID(ctx context.Context, id uuid.UUID) (*entity.User, error)
	FindByEmail(ctx context.Context, email string) (*entity.User, error)
	FindByGoogleSub(ctx context.Context, sub string) (*entity.User, error)
	Create(ctx context.Context, u *entity.User) error
	Update(ctx context.Context, u *entity.User) error
}

// RefreshTokenRepository persiste los hashes de refresh tokens.
// FindByHash devuelve domain.ErrUnauthorized si no existe.
type RefreshTokenRepository interface {
	Create(ctx context.Context, t *entity.RefreshToken) error
	FindByHash(ctx context.Context, hash string) (*entity.RefreshToken, error)
	Revoke(ctx context.Context, id uuid.UUID, at time.Time) error
}
