// Package entity contiene las entidades de dominio puras (sin tags de persistencia).
package entity

import (
	"time"

	"github.com/google/uuid"
)

type AuthProvider string

const (
	AuthProviderGoogle AuthProvider = "google"
	AuthProviderLocal  AuthProvider = "local"
)

// User es la entidad central de autenticación y perfil.
type User struct {
	ID           uuid.UUID
	Email        string
	FullName     string
	AvatarURL    *string
	AuthProvider AuthProvider
	GoogleSub    *string
	CreatedAt    time.Time
	UpdatedAt    time.Time
}

// RefreshToken representa una sesión renovable; solo se guarda el hash.
type RefreshToken struct {
	ID        uuid.UUID
	UserID    uuid.UUID
	TokenHash string
	ExpiresAt time.Time
	RevokedAt *time.Time
	CreatedAt time.Time
}

// Usable indica si el token no está revocado ni vencido en el instante dado.
func (t RefreshToken) Usable(now time.Time) bool {
	return t.RevokedAt == nil && now.Before(t.ExpiresAt)
}
