package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// ActivityLogModel maps the activity_logs table.
type ActivityLogModel struct {
	PrimaryKey
	UserID          uuid.UUID `gorm:"type:uuid;not null;index:idx_activity_logs_user_performed_at,priority:1"`
	ActivityType    string    `gorm:"type:varchar(32);not null"`
	Title           string    `gorm:"type:varchar(160);not null"`
	DurationMinutes int       `gorm:"type:integer;not null"`
	CaloriesBurned  float64   `gorm:"type:numeric(7,2);not null"`
	Notes           *string   `gorm:"type:text"`
	PerformedAt     time.Time `gorm:"not null;index:idx_activity_logs_user_performed_at,priority:2,sort:desc"`
	CreatedAt       time.Time `gorm:"not null"`
}

func (ActivityLogModel) TableName() string { return "activity_logs" }

// ToDomain converts ActivityLogModel into a pure domain entity.
func (m ActivityLogModel) ToDomain() *entity.ActivityLog {
	return &entity.ActivityLog{
		ID:              m.ID,
		UserID:          m.UserID,
		ActivityType:    entity.ActivityType(m.ActivityType),
		Title:           m.Title,
		DurationMinutes: m.DurationMinutes,
		CaloriesBurned:  m.CaloriesBurned,
		Notes:           m.Notes,
		PerformedAt:     m.PerformedAt,
		CreatedAt:       m.CreatedAt,
	}
}

// ActivityLogFromDomain converts a domain ActivityLog into a GORM persistence model.
func ActivityLogFromDomain(a *entity.ActivityLog) ActivityLogModel {
	return ActivityLogModel{
		PrimaryKey:      PrimaryKey{ID: a.ID},
		UserID:          a.UserID,
		ActivityType:    string(a.ActivityType),
		Title:           a.Title,
		DurationMinutes: a.DurationMinutes,
		CaloriesBurned:  a.CaloriesBurned,
		Notes:           a.Notes,
		PerformedAt:     a.PerformedAt,
		CreatedAt:       a.CreatedAt,
	}
}

// FromDomain populates ActivityLogModel from a domain ActivityLog.
func (m *ActivityLogModel) FromDomain(src *entity.ActivityLog) {
	*m = ActivityLogFromDomain(src)
}
