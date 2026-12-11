package auth

import (
	"context"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// GetCurrentUserUseCase devuelve el perfil del usuario autenticado.
type GetCurrentUserUseCase struct{ users repository.UserRepository }

func NewGetCurrentUserUseCase(users repository.UserRepository) *GetCurrentUserUseCase {
	return &GetCurrentUserUseCase{users: users}
}

func (uc *GetCurrentUserUseCase) Execute(ctx context.Context, id uuid.UUID) (*entity.User, error) {
	return uc.users.FindByID(ctx, id)
}
