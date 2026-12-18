package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// ProgressPhotoCategory identifies the pose/angle of a local progress photo.
type ProgressPhotoCategory string

const (
	ProgressPhotoFront ProgressPhotoCategory = "front"
	ProgressPhotoSide  ProgressPhotoCategory = "side"
	ProgressPhotoBack  ProgressPhotoCategory = "back"
)

// Valid reports whether c is a supported progress photo category.
func (c ProgressPhotoCategory) Valid() bool {
	switch c {
	case ProgressPhotoFront, ProgressPhotoSide, ProgressPhotoBack:
		return true
	default:
		return false
	}
}

const MaxProgressPhotoFileNameRunes = 255

// ProgressPhoto stores metadata only for a private local progress photo on the user's device.
type ProgressPhoto struct {
	ID               uuid.UUID
	UserID           uuid.UUID
	FileName         string
	Category         ProgressPhotoCategory
	WeightKgSnapshot *float64
	TakenAt          time.Time
	CreatedAt        time.Time
}

// Validate enforces domain invariants on ProgressPhoto, ensuring FileName is strictly relative.
func (p *ProgressPhoto) Validate() error {
	if p.UserID == uuid.Nil {
		return domain.NewValidationError("user_id is required")
	}
	trimmed := strings.TrimSpace(p.FileName)
	if trimmed == "" {
		return domain.NewValidationError("file_name is required")
	}
	if utf8.RuneCountInString(trimmed) > MaxProgressPhotoFileNameRunes {
		return domain.NewValidationError("file_name must be 255 characters or fewer")
	}
	if trimmed == "." ||
		strings.ContainsAny(trimmed, `/\`) ||
		strings.Contains(trimmed, "..") ||
		strings.ContainsRune(trimmed, '\x00') {
		return domain.NewValidationError("file_name must be a relative filename without path separators")
	}
	p.FileName = trimmed

	if !p.Category.Valid() {
		return domain.NewValidationError("category must be front, side, or back")
	}
	if p.WeightKgSnapshot != nil {
		w := *p.WeightKgSnapshot
		if math.IsNaN(w) || math.IsInf(w, 0) || w < MinWeightKg || w > MaxWeightKg {
			return domain.NewValidationError("weight_kg_snapshot must be between 30 and 300")
		}
	}
	if p.TakenAt.IsZero() {
		return domain.NewValidationError("taken_at is required")
	}
	return nil
}
