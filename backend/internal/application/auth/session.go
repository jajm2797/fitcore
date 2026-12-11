package auth

import (
	"context"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// sessionIssuer emite el par de tokens y persiste el hash del refresh token.
type sessionIssuer struct {
	tokens  TokenProvider
	refresh repository.RefreshTokenRepository
	now     func() time.Time
}

func (s sessionIssuer) issue(ctx context.Context, user *entity.User) (*Session, error) {
	access, accessExp, err := s.tokens.NewAccessToken(user.ID)
	if err != nil {
		return nil, err
	}
	refresh, refreshExp, err := s.tokens.NewRefreshToken(user.ID)
	if err != nil {
		return nil, err
	}
	id, err := uuid.NewV7()
	if err != nil {
		return nil, err
	}
	rt := &entity.RefreshToken{
		ID:        id,
		UserID:    user.ID,
		TokenHash: HashToken(refresh),
		ExpiresAt: refreshExp,
		CreatedAt: s.now().UTC(),
	}
	if err := s.refresh.Create(ctx, rt); err != nil {
		return nil, err
	}
	return &Session{
		AccessToken: access, AccessExpiresAt: accessExp,
		RefreshToken: refresh, RefreshExpiresAt: refreshExp,
		User: user,
	}, nil
}
