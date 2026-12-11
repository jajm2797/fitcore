// Package auth contiene los casos de uso de autenticación (Google Sign-In + JWT).
package auth

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// GoogleClaims son los datos verificados del id_token de Google.
type GoogleClaims struct {
	Sub       string
	Email     string
	FullName  string
	AvatarURL string
}

// GoogleTokenVerifier valida un id_token; devuelve domain.ErrInvalidGoogleToken si es inválido.
type GoogleTokenVerifier interface {
	Verify(ctx context.Context, idToken string) (GoogleClaims, error)
}

// TokenProvider emite y valida los tokens propios de la API.
type TokenProvider interface {
	NewAccessToken(userID uuid.UUID) (token string, expiresAt time.Time, err error)
	NewRefreshToken(userID uuid.UUID) (token string, expiresAt time.Time, err error)
	ParseAccessToken(token string) (uuid.UUID, error)
	ParseRefreshToken(token string) (uuid.UUID, error)
}

// Session es el resultado de autenticar o renovar una sesión.
type Session struct {
	AccessToken      string
	AccessExpiresAt  time.Time
	RefreshToken     string
	RefreshExpiresAt time.Time
	User             *entity.User
}

// HashToken devuelve el SHA-256 hexadecimal con el que se almacena un refresh token.
func HashToken(token string) string {
	sum := sha256.Sum256([]byte(token))
	return hex.EncodeToString(sum[:])
}
