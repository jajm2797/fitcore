package model

import (
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// MealScheduleModel maps the meal_schedules table.
type MealScheduleModel struct {
	Base
	UserID        uuid.UUID `gorm:"type:uuid;not null;index"`
	MealType      string    `gorm:"type:varchar(24);not null"`
	Label         string    `gorm:"type:varchar(60);not null"`
	ScheduledTime string    `gorm:"type:varchar(5);not null"`
	Enabled       bool      `gorm:"not null;default:false"`
}

func (MealScheduleModel) TableName() string { return "meal_schedules" }

// ToDomain converts MealScheduleModel into a pure domain entity.
func (m MealScheduleModel) ToDomain() entity.MealSchedule {
	return entity.MealSchedule{
		ID:            m.ID,
		UserID:        m.UserID,
		MealType:      entity.MealType(m.MealType),
		Label:         m.Label,
		ScheduledTime: m.ScheduledTime,
		Enabled:       m.Enabled,
		CreatedAt:     m.CreatedAt,
		UpdatedAt:     m.UpdatedAt,
	}
}

// MealScheduleFromDomain converts a domain MealSchedule into a GORM persistence model.
func MealScheduleFromDomain(s *entity.MealSchedule) MealScheduleModel {
	return MealScheduleModel{
		Base: Base{
			PrimaryKey: PrimaryKey{ID: s.ID},
			CreatedAt:  s.CreatedAt,
			UpdatedAt:  s.UpdatedAt,
		},
		UserID:        s.UserID,
		MealType:      string(s.MealType),
		Label:         s.Label,
		ScheduledTime: s.ScheduledTime,
		Enabled:       s.Enabled,
	}
}
