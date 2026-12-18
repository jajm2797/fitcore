package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ProgressPhotoModel maps the progress_photos table.
type ProgressPhotoModel struct {
	PrimaryKey
	UserID           uuid.UUID `gorm:"type:uuid;not null;index:idx_progress_photos_user_taken_at,priority:1"`
	FileName         string    `gorm:"type:varchar(255);not null"`
	Category         string    `gorm:"type:varchar(16);not null"`
	WeightKgSnapshot *float64  `gorm:"type:numeric(5,2)"`
	TakenAt          time.Time `gorm:"not null;index:idx_progress_photos_user_taken_at,priority:2,sort:desc"`
	CreatedAt        time.Time `gorm:"not null"`
}

func (ProgressPhotoModel) TableName() string { return "progress_photos" }

// ToDomain converts ProgressPhotoModel into a pure domain entity.
func (m ProgressPhotoModel) ToDomain() *entity.ProgressPhoto {
	return &entity.ProgressPhoto{
		ID:               m.ID,
		UserID:           m.UserID,
		FileName:         m.FileName,
		Category:         entity.ProgressPhotoCategory(m.Category),
		WeightKgSnapshot: m.WeightKgSnapshot,
		TakenAt:          m.TakenAt,
		CreatedAt:        m.CreatedAt,
	}
}

// ProgressPhotoFromDomain converts a domain ProgressPhoto into a GORM persistence model.
func ProgressPhotoFromDomain(p *entity.ProgressPhoto) ProgressPhotoModel {
	return ProgressPhotoModel{
		PrimaryKey:       PrimaryKey{ID: p.ID},
		UserID:           p.UserID,
		FileName:         p.FileName,
		Category:         string(p.Category),
		WeightKgSnapshot: p.WeightKgSnapshot,
		TakenAt:          p.TakenAt,
		CreatedAt:        p.CreatedAt,
	}
}
