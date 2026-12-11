package model

import (
	"gorm.io/gorm"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// UserModel es el modelo de persistencia de la tabla users.
type UserModel struct {
	Base
	Email        string         `gorm:"type:varchar(255);not null;uniqueIndex"`
	FullName     string         `gorm:"type:varchar(255);not null"`
	AvatarURL    *string        `gorm:"type:text"`
	AuthProvider string         `gorm:"type:varchar(32);not null;default:'google'"`
	GoogleSub    *string        `gorm:"type:varchar(255);uniqueIndex"`
	DeletedAt    gorm.DeletedAt `gorm:"index"`
}

func (UserModel) TableName() string { return "users" }

// ToDomain mapea el modelo a la entidad de dominio.
func (m UserModel) ToDomain() *entity.User {
	return &entity.User{
		ID:           m.ID,
		Email:        m.Email,
		FullName:     m.FullName,
		AvatarURL:    m.AvatarURL,
		AuthProvider: entity.AuthProvider(m.AuthProvider),
		GoogleSub:    m.GoogleSub,
		CreatedAt:    m.CreatedAt,
		UpdatedAt:    m.UpdatedAt,
	}
}

// UserFromDomain mapea la entidad de dominio al modelo de persistencia.
func UserFromDomain(u *entity.User) UserModel {
	return UserModel{
		Base: Base{
			PrimaryKey: PrimaryKey{ID: u.ID},
			CreatedAt:  u.CreatedAt,
			UpdatedAt:  u.UpdatedAt,
		},
		Email:        u.Email,
		FullName:     u.FullName,
		AvatarURL:    u.AvatarURL,
		AuthProvider: string(u.AuthProvider),
		GoogleSub:    u.GoogleSub,
	}
}

// FromDomain carga los campos de la entidad en el modelo (según lo pedido por el contrato).
func (m *UserModel) FromDomain(u *entity.User) { *m = UserFromDomain(u) }
