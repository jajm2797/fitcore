// Package security contiene adaptadores de verificación de Google y emisión de JWT.
package security

import (
	"errors"
	"fmt"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

const (
	AccessTokenTTL  = 15 * time.Minute
	RefreshTokenTTL = 7 * 24 * time.Hour

	typeAccess  = "access"
	typeRefresh = "refresh"
)

type claims struct {
	Type string `json:"typ"`
	jwt.RegisteredClaims
}

// JWTProvider emite y valida access/refresh tokens HS256.
type JWTProvider struct {
	secret     []byte
	accessTTL  time.Duration
	refreshTTL time.Duration
	now        func() time.Time
}

func NewJWTProvider(secret string) *JWTProvider {
	return &JWTProvider{
		secret:     []byte(secret),
		accessTTL:  AccessTokenTTL,
		refreshTTL: RefreshTokenTTL,
		now:        time.Now,
	}
}

func (p *JWTProvider) NewAccessToken(userID uuid.UUID) (string, time.Time, error) {
	return p.sign(userID, typeAccess, p.accessTTL)
}

// NewRefreshToken incluye un jti UUIDv7 para que cada token (y su hash) sea único.
func (p *JWTProvider) NewRefreshToken(userID uuid.UUID) (string, time.Time, error) {
	return p.sign(userID, typeRefresh, p.refreshTTL)
}

func (p *JWTProvider) sign(userID uuid.UUID, typ string, ttl time.Duration) (string, time.Time, error) {
	jti, err := uuid.NewV7()
	if err != nil {
		return "", time.Time{}, err
	}
	now := p.now().UTC()
	exp := now.Add(ttl)
	tok := jwt.NewWithClaims(jwt.SigningMethodHS256, claims{
		Type: typ,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   userID.String(),
			ID:        jti.String(),
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(exp),
		},
	})
	signed, err := tok.SignedString(p.secret)
	if err != nil {
		return "", time.Time{}, fmt.Errorf("sign jwt: %w", err)
	}
	return signed, exp, nil
}

func (p *JWTProvider) ParseAccessToken(token string) (uuid.UUID, error) {
	return p.parse(token, typeAccess)
}

func (p *JWTProvider) ParseRefreshToken(token string) (uuid.UUID, error) {
	return p.parse(token, typeRefresh)
}

func (p *JWTProvider) parse(token, wantType string) (uuid.UUID, error) {
	var c claims
	_, err := jwt.ParseWithClaims(token, &c, func(*jwt.Token) (any, error) { return p.secret, nil },
		jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}),
		jwt.WithTimeFunc(p.now),
		jwt.WithExpirationRequired(),
	)
	if err != nil || c.Type != wantType {
		return uuid.Nil, errors.Join(domain.ErrUnauthorized, err)
	}
	id, err := uuid.Parse(c.Subject)
	if err != nil {
		return uuid.Nil, domain.ErrUnauthorized
	}
	return id, nil
}
