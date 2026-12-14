package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// MealLogModel maps the meal_logs table.
type MealLogModel struct {
	PrimaryKey
	UserID    uuid.UUID `gorm:"type:uuid;not null;index:idx_meal_logs_user_logged_at,priority:1"`
	MealType  string    `gorm:"type:varchar(24);not null"`
	Name      string    `gorm:"type:varchar(160);not null"`
	Source    string    `gorm:"type:varchar(24);not null"`
	Calories  float64   `gorm:"type:numeric(7,2);not null"`
	ProteinG  float64   `gorm:"type:numeric(6,2);not null"`
	CarbsG    float64   `gorm:"type:numeric(6,2);not null"`
	FatsG     float64   `gorm:"type:numeric(6,2);not null"`
	Notes     *string   `gorm:"type:text"`
	LoggedAt  time.Time `gorm:"not null;index:idx_meal_logs_user_logged_at,priority:2,sort:desc"`
	CreatedAt time.Time `gorm:"not null"`
}

func (MealLogModel) TableName() string { return "meal_logs" }

// ToDomain converts MealLogModel into a pure domain entity.
func (m MealLogModel) ToDomain() *entity.MealLog {
	return &entity.MealLog{
		ID:        m.ID,
		UserID:    m.UserID,
		MealType:  entity.MealType(m.MealType),
		Name:      m.Name,
		Source:    entity.MealSource(m.Source),
		Calories:  m.Calories,
		ProteinG:  m.ProteinG,
		CarbsG:    m.CarbsG,
		FatsG:     m.FatsG,
		Notes:     m.Notes,
		LoggedAt:  m.LoggedAt,
		CreatedAt: m.CreatedAt,
	}
}

// MealLogFromDomain converts a domain MealLog into a GORM persistence model.
func MealLogFromDomain(m *entity.MealLog) MealLogModel {
	return MealLogModel{
		PrimaryKey: PrimaryKey{ID: m.ID},
		UserID:     m.UserID,
		MealType:   string(m.MealType),
		Name:       m.Name,
		Source:     string(m.Source),
		Calories:   m.Calories,
		ProteinG:   m.ProteinG,
		CarbsG:     m.CarbsG,
		FatsG:      m.FatsG,
		Notes:      m.Notes,
		LoggedAt:   m.LoggedAt,
		CreatedAt:  m.CreatedAt,
	}
}

// FromDomain populates MealLogModel from a domain MealLog.
func (m *MealLogModel) FromDomain(src *entity.MealLog) {
	*m = MealLogFromDomain(src)
}

// HydrationLogModel maps the hydration_logs table.
type HydrationLogModel struct {
	PrimaryKey
	UserID    uuid.UUID `gorm:"type:uuid;not null;index:idx_hydration_logs_user_logged_at,priority:1"`
	AmountMl  int       `gorm:"type:integer;not null"`
	LoggedAt  time.Time `gorm:"not null;index:idx_hydration_logs_user_logged_at,priority:2,sort:desc"`
	CreatedAt time.Time `gorm:"not null"`
}

func (HydrationLogModel) TableName() string { return "hydration_logs" }

// ToDomain converts HydrationLogModel into a pure domain entity.
func (m HydrationLogModel) ToDomain() *entity.HydrationLog {
	return &entity.HydrationLog{
		ID:        m.ID,
		UserID:    m.UserID,
		AmountMl:  m.AmountMl,
		LoggedAt:  m.LoggedAt,
		CreatedAt: m.CreatedAt,
	}
}

// HydrationLogFromDomain converts a domain HydrationLog into a GORM persistence model.
func HydrationLogFromDomain(h *entity.HydrationLog) HydrationLogModel {
	return HydrationLogModel{
		PrimaryKey: PrimaryKey{ID: h.ID},
		UserID:     h.UserID,
		AmountMl:   h.AmountMl,
		LoggedAt:   h.LoggedAt,
		CreatedAt:  h.CreatedAt,
	}
}

// FromDomain populates HydrationLogModel from a domain HydrationLog.
func (m *HydrationLogModel) FromDomain(src *entity.HydrationLog) {
	*m = HydrationLogFromDomain(src)
}
