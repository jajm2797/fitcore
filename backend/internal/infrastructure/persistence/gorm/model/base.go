// Package model contiene los modelos GORM (tags de persistencia). Las
// entidades de dominio NUNCA llevan etiquetas GORM.
package model

import (
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
)

// PrimaryKey aporta una PK UUIDv7 (ordenable por tiempo) generada en BeforeCreate.
type PrimaryKey struct {
	ID uuid.UUID `gorm:"type:uuid;primaryKey"`
}

// BeforeCreate asigna un UUIDv7 si no hay ID.
func (p *PrimaryKey) BeforeCreate(_ *gorm.DB) error {
	if p.ID != uuid.Nil {
		return nil
	}
	id, err := uuid.NewV7()
	if err != nil {
		return err
	}
	p.ID = id
	return nil
}

// Base es el modelo base con PK UUIDv7 y marcas de auditoría.
type Base struct {
	PrimaryKey
	CreatedAt time.Time `gorm:"not null"`
	UpdatedAt time.Time `gorm:"not null"`
}
