// Package user contiene la entidad de dominio User (sin dependencias de persistencia).
package user

import (
	"time"

	"github.com/google/uuid"
)

type AuthProvider string

const (
	ProviderGoogle AuthProvider = "google"
	ProviderLocal  AuthProvider = "local"
)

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
