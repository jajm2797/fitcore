package auth

import (
	"context"
	"errors"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/domain/repository"
)

// AuthenticateWithGoogleUseCase valida el id_token, crea/actualiza el usuario y abre sesión.
type AuthenticateWithGoogleUseCase struct {
	verifier GoogleTokenVerifier
	users    repository.UserRepository
	issuer   sessionIssuer
	now      func() time.Time
}

func NewAuthenticateWithGoogleUseCase(
	verifier GoogleTokenVerifier,
	users repository.UserRepository,
	refresh repository.RefreshTokenRepository,
	tokens TokenProvider,
) *AuthenticateWithGoogleUseCase {
	return &AuthenticateWithGoogleUseCase{
		verifier: verifier,
		users:    users,
		issuer:   sessionIssuer{tokens: tokens, refresh: refresh, now: time.Now},
		now:      time.Now,
	}
}

func (uc *AuthenticateWithGoogleUseCase) Execute(ctx context.Context, idToken string) (*Session, error) {
	if idToken == "" {
		return nil, domain.ErrInvalidGoogleToken
	}
	claims, err := uc.verifier.Verify(ctx, idToken)
	if err != nil {
		return nil, err
	}

	user, err := uc.upsertUser(ctx, claims)
	if err != nil {
		return nil, err
	}
	return uc.issuer.issue(ctx, user)
}

func (uc *AuthenticateWithGoogleUseCase) upsertUser(ctx context.Context, c GoogleClaims) (*entity.User, error) {
	user, err := uc.users.FindByGoogleSub(ctx, c.Sub)
	if errors.Is(err, domain.ErrUserNotFound) {
		user, err = uc.users.FindByEmail(ctx, c.Email)
	}
	if err != nil && !errors.Is(err, domain.ErrUserNotFound) {
		return nil, err
	}

	avatar := optional(c.AvatarURL)

	if user == nil {
		id, err := uuid.NewV7()
		if err != nil {
			return nil, err
		}
		now := uc.now().UTC()
		sub := c.Sub
		user = &entity.User{
			ID: id, Email: c.Email, FullName: c.FullName, AvatarURL: avatar,
			AuthProvider: entity.AuthProviderGoogle, GoogleSub: &sub,
			CreatedAt: now, UpdatedAt: now,
		}
		return user, uc.users.Create(ctx, user)
	}

	// Usuario existente: sincroniza perfil y vincula google_sub si venía por email.
	user.FullName = c.FullName
	user.AvatarURL = avatar
	if user.GoogleSub == nil {
		sub := c.Sub
		user.GoogleSub = &sub
	}
	return user, uc.users.Update(ctx, user)
}

func optional(s string) *string {
	if s == "" {
		return nil
	}
	return &s
}
