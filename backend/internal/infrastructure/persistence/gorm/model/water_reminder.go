package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// WaterReminderModel maps the water_reminders table.
type WaterReminderModel struct {
	PrimaryKey
	UserID          uuid.UUID `gorm:"type:uuid;not null;uniqueIndex"`
	StartMinute     int       `gorm:"type:integer;not null"`
	EndMinute       int       `gorm:"type:integer;not null"`
	IntervalMinutes int       `gorm:"type:integer;not null"`
	IsEnabled       bool      `gorm:"not null;default:false"`
	UpdatedAt       time.Time `gorm:"not null"`
}

func (WaterReminderModel) TableName() string { return "water_reminders" }

// ToDomain converts WaterReminderModel into a pure domain entity.
func (m WaterReminderModel) ToDomain() *entity.WaterReminder {
	return &entity.WaterReminder{
		ID:              m.ID,
		UserID:          m.UserID,
		StartMinute:     m.StartMinute,
		EndMinute:       m.EndMinute,
		IntervalMinutes: m.IntervalMinutes,
		IsEnabled:       m.IsEnabled,
		UpdatedAt:       m.UpdatedAt,
	}
}

// WaterReminderFromDomain converts a domain WaterReminder into a GORM persistence model.
func WaterReminderFromDomain(w *entity.WaterReminder) WaterReminderModel {
	return WaterReminderModel{
		PrimaryKey:      PrimaryKey{ID: w.ID},
		UserID:          w.UserID,
		StartMinute:     w.StartMinute,
		EndMinute:       w.EndMinute,
		IntervalMinutes: w.IntervalMinutes,
		IsEnabled:       w.IsEnabled,
		UpdatedAt:       w.UpdatedAt,
	}
}
