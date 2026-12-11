package model

import "gorm.io/gorm"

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
