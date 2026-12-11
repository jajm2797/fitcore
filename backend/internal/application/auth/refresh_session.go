package auth

import (
	"context"
	"errors"
	"time"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// RefreshSessionUseCase rota el refresh token: revoca el presentado y emite un par nuevo.
type RefreshSessionUseCase struct {
	users   repository.UserRepository
	refresh repository.RefreshTokenRepository
	tokens  TokenProvider
	issuer  sessionIssuer
	now     func() time.Time
}

func NewRefreshSessionUseCase(
	users repository.UserRepository,
	refresh repository.RefreshTokenRepository,
	tokens TokenProvider,
) *RefreshSessionUseCase {
	return &RefreshSessionUseCase{
		users: users, refresh: refresh, tokens: tokens,
		issuer: sessionIssuer{tokens: tokens, refresh: refresh, now: time.Now},
		now:    time.Now,
	}
}

func (uc *RefreshSessionUseCase) Execute(ctx context.Context, refreshToken string) (*Session, error) {
	userID, err := uc.tokens.ParseRefreshToken(refreshToken)
	if err != nil {
		return nil, domain.ErrUnauthorized
	}
	stored, err := uc.refresh.FindByHash(ctx, HashToken(refreshToken))
	if err != nil {
		return nil, err
	}
	if stored.UserID != userID || !stored.Usable(uc.now()) {
		return nil, domain.ErrUnauthorized
	}
	user, err := uc.users.FindByID(ctx, userID)
	if errors.Is(err, domain.ErrUserNotFound) {
		return nil, domain.ErrUnauthorized
	}
	if err != nil {
		return nil, err
	}
	if err := uc.refresh.Revoke(ctx, stored.ID, uc.now().UTC()); err != nil {
		return nil, err
	}
	return uc.issuer.issue(ctx, user)
}
