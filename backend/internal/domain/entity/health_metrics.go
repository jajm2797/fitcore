package entity

import (
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

const (
	DefaultHealthSourceApp = "health_connect"
	MaxHealthSteps         = 250000
	MaxHealthActiveKcal    = 15000.0
	MinHealthHeartRate     = 30
	MaxHealthHeartRate     = 230
	MaxHealthSleepMinutes  = 1440
	MinHealthMetricDate    = "2020-01-01"
)

// HealthDailyMetric represents daily wearable telemetry synced from Android Health Connect.
type HealthDailyMetric struct {
	ID             uuid.UUID
	UserID         uuid.UUID
	MetricDate     string
	Steps          int
	ActiveCalories float64
	AvgHeartRate   *int
	SleepMinutes   *int
	SourceApp      string
	SyncedAt       time.Time
}

// Validate checks field invariants and ensures metric_date is within [2020-01-01, tomorrow in loc].
func (m *HealthDailyMetric) Validate(nowInTZ time.Time) error {
	if m.UserID == uuid.Nil {
		return domain.ErrUnauthorized
	}

	m.MetricDate = strings.TrimSpace(m.MetricDate)
	parsedDate, err := time.Parse("2006-01-02", m.MetricDate)
	if err != nil {
		return domain.NewValidationError("metric_date must be YYYY-MM-DD")
	}
	minDate, _ := time.Parse("2006-01-02", MinHealthMetricDate)
	if parsedDate.Before(minDate) {
		return domain.NewValidationError("metric_date cannot be before 2020-01-01")
	}
	tomorrowLocal := nowInTZ.AddDate(0, 0, 1).Format("2006-01-02")
	if m.MetricDate > tomorrowLocal {
		return domain.NewValidationError("metric_date cannot be in the future beyond tomorrow")
	}

	if m.Steps < 0 || m.Steps > MaxHealthSteps {
		return domain.NewValidationError("steps must be between 0 and 250000")
	}
	if math.IsNaN(m.ActiveCalories) || math.IsInf(m.ActiveCalories, 0) ||
		m.ActiveCalories < 0 || m.ActiveCalories > MaxHealthActiveKcal {
		return domain.NewValidationError("active_calories must be between 0 and 15000")
	}
	if m.AvgHeartRate != nil && (*m.AvgHeartRate < MinHealthHeartRate || *m.AvgHeartRate > MaxHealthHeartRate) {
		return domain.NewValidationError("avg_heart_rate must be between 30 and 230")
	}
	if m.SleepMinutes != nil && (*m.SleepMinutes < 0 || *m.SleepMinutes > MaxHealthSleepMinutes) {
		return domain.NewValidationError("sleep_minutes must be between 0 and 1440")
	}

	m.SourceApp = strings.TrimSpace(m.SourceApp)
	if m.SourceApp == "" {
		m.SourceApp = DefaultHealthSourceApp
	}
	if utf8.RuneCountInString(m.SourceApp) > 120 {
		return domain.NewValidationError("source_app must be 120 characters or fewer")
	}

	return nil
}
