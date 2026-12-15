package model

import (
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

// HealthDailyMetricModel maps the health_daily_metrics table.
type HealthDailyMetricModel struct {
	PrimaryKey
	UserID         uuid.UUID `gorm:"type:uuid;not null;uniqueIndex:health_daily_metrics_user_date_unique"`
	MetricDate     time.Time `gorm:"type:date;not null;uniqueIndex:health_daily_metrics_user_date_unique"`
	Steps          int       `gorm:"type:integer;not null;default:0"`
	ActiveCalories float64   `gorm:"type:numeric(7,2);not null;default:0"`
	AvgHeartRate   *int      `gorm:"type:smallint"`
	SleepMinutes   *int      `gorm:"type:integer"`
	SourceApp      string    `gorm:"type:varchar(120);not null;default:'health_connect'"`
	SyncedAt       time.Time `gorm:"not null"`
}

func (HealthDailyMetricModel) TableName() string { return "health_daily_metrics" }

// ToDomain converts HealthDailyMetricModel into a pure domain entity.
func (m HealthDailyMetricModel) ToDomain() *entity.HealthDailyMetric {
	return &entity.HealthDailyMetric{
		ID:             m.ID,
		UserID:         m.UserID,
		MetricDate:     m.MetricDate.UTC().Format("2006-01-02"),
		Steps:          m.Steps,
		ActiveCalories: m.ActiveCalories,
		AvgHeartRate:   m.AvgHeartRate,
		SleepMinutes:   m.SleepMinutes,
		SourceApp:      m.SourceApp,
		SyncedAt:       m.SyncedAt,
	}
}

// HealthDailyMetricFromDomain converts a domain HealthDailyMetric into a GORM persistence model.
func HealthDailyMetricFromDomain(h *entity.HealthDailyMetric) (HealthDailyMetricModel, error) {
	parsedDate, err := time.Parse("2006-01-02", h.MetricDate)
	if err != nil {
		return HealthDailyMetricModel{}, err
	}
	return HealthDailyMetricModel{
		PrimaryKey:     PrimaryKey{ID: h.ID},
		UserID:         h.UserID,
		MetricDate:     parsedDate.UTC(),
		Steps:          h.Steps,
		ActiveCalories: h.ActiveCalories,
		AvgHeartRate:   h.AvgHeartRate,
		SleepMinutes:   h.SleepMinutes,
		SourceApp:      h.SourceApp,
		SyncedAt:       h.SyncedAt,
	}, nil
}
