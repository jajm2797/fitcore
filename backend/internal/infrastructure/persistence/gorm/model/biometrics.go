package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// UserBiometricsModel maps the user_biometrics table.
type UserBiometricsModel struct {
	Base
	UserID        uuid.UUID `gorm:"type:uuid;not null;uniqueIndex"`
	BirthDate     time.Time `gorm:"type:date;not null"`
	BiologicalSex string    `gorm:"type:varchar(16);not null"`
	HeightCm      float64   `gorm:"type:numeric(5,2);not null"`
	ActivityLevel string    `gorm:"type:varchar(32);not null"`
	GoalType      string    `gorm:"type:varchar(32);not null"`
}

func (UserBiometricsModel) TableName() string { return "user_biometrics" }

// ToDomain converts the persistence model into a pure domain entity.
func (m UserBiometricsModel) ToDomain() *entity.UserBiometrics {
	return &entity.UserBiometrics{
		ID:            m.ID,
		UserID:        m.UserID,
		BirthDate:     m.BirthDate,
		BiologicalSex: entity.BiologicalSex(m.BiologicalSex),
		HeightCm:      m.HeightCm,
		ActivityLevel: entity.ActivityLevel(m.ActivityLevel),
		GoalType:      entity.GoalType(m.GoalType),
		CreatedAt:     m.CreatedAt,
		UpdatedAt:     m.UpdatedAt,
	}
}

// UserBiometricsFromDomain converts a domain entity into a GORM persistence model.
func UserBiometricsFromDomain(b *entity.UserBiometrics) UserBiometricsModel {
	return UserBiometricsModel{
		Base: Base{
			PrimaryKey: PrimaryKey{ID: b.ID},
			CreatedAt:  b.CreatedAt,
			UpdatedAt:  b.UpdatedAt,
		},
		UserID:        b.UserID,
		BirthDate:     b.BirthDate,
		BiologicalSex: string(b.BiologicalSex),
		HeightCm:      b.HeightCm,
		ActivityLevel: string(b.ActivityLevel),
		GoalType:      string(b.GoalType),
	}
}

// FromDomain populates the GORM model from a domain entity.
func (m *UserBiometricsModel) FromDomain(b *entity.UserBiometrics) {
	*m = UserBiometricsFromDomain(b)
}

// WeightLogModel maps the weight_logs table.
type WeightLogModel struct {
	PrimaryKey
	UserID     uuid.UUID `gorm:"type:uuid;not null;index"`
	WeightKg   float64   `gorm:"type:numeric(5,2);not null"`
	BodyFatPct *float64  `gorm:"type:numeric(4,2)"`
	WaistCm    *float64  `gorm:"type:numeric(5,2)"`
	Notes      *string   `gorm:"type:text"`
	RecordedAt time.Time `gorm:"not null"`
	CreatedAt  time.Time `gorm:"not null"`
}

func (WeightLogModel) TableName() string { return "weight_logs" }

// ToDomain converts the persistence model into a pure domain entity.
func (m WeightLogModel) ToDomain() *entity.WeightLog {
	return &entity.WeightLog{
		ID:         m.ID,
		UserID:     m.UserID,
		WeightKg:   m.WeightKg,
		BodyFatPct: m.BodyFatPct,
		WaistCm:    m.WaistCm,
		Notes:      m.Notes,
		RecordedAt: m.RecordedAt,
		CreatedAt:  m.CreatedAt,
	}
}

// WeightLogFromDomain converts a domain entity into a GORM persistence model.
func WeightLogFromDomain(w *entity.WeightLog) WeightLogModel {
	return WeightLogModel{
		PrimaryKey: PrimaryKey{ID: w.ID},
		UserID:     w.UserID,
		WeightKg:   w.WeightKg,
		BodyFatPct: w.BodyFatPct,
		WaistCm:    w.WaistCm,
		Notes:      w.Notes,
		RecordedAt: w.RecordedAt,
		CreatedAt:  w.CreatedAt,
	}
}

// FromDomain populates the GORM model from a domain entity.
func (m *WeightLogModel) FromDomain(w *entity.WeightLog) {
	*m = WeightLogFromDomain(w)
}
