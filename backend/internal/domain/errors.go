// Package domain defines typed errors shared across all application layers.
package domain

import (
	"errors"
	"fmt"
)

var (
	ErrUserNotFound       = errors.New("user not found")
	ErrInvalidCredentials = errors.New("invalid credentials")
	ErrInvalidGoogleToken = errors.New("invalid google token")
	ErrUnauthorized       = errors.New("unauthorized")
	ErrBiometricsNotFound   = errors.New("biometrics profile not found")
	ErrWeightLogNotFound    = errors.New("weight log not found")
	ErrMealLogNotFound       = errors.New("meal log not found")
	ErrFavoriteMealNotFound  = errors.New("favorite meal not found")
	ErrWaterReminderNotFound = errors.New("water reminder not found")
	ErrRecipeNotFound        = errors.New("recipe not found")
	ErrActivityLogNotFound      = errors.New("activity log not found")
	ErrExerciseNotFound         = errors.New("exercise not found")
	ErrRoutineNotFound          = errors.New("routine not found")
	ErrWorkoutSessionNotFound   = errors.New("workout session not found")
	ErrWorkoutSessionFinished   = errors.New("workout session already finished")
	ErrSpinningSessionNotFound  = errors.New("spinning session not found")
	ErrHealthMetricNotFound     = errors.New("health daily metric not found")
	ErrProgressPhotoNotFound    = errors.New("progress photo not found")
	ErrBarcodeFoodNotFound      = errors.New("barcode food not found")
	ErrUpstreamUnavailable      = errors.New("upstream food service unavailable")
	ErrUpstreamTimeout          = errors.New("upstream food service timeout")
	ErrAIServiceUnavailable     = errors.New("ai service unavailable")
	ErrAIEstimationFailed   = errors.New("ai estimation failed")
	ErrValidation           = errors.New("validation error")
)

// ValidationError wraps ErrValidation with a human-readable reason safe for client responses.
type ValidationError struct {
	Reason string
}

// NewValidationError creates a typed domain validation error.
func NewValidationError(reason string) error {
	return ValidationError{Reason: reason}
}

func (e ValidationError) Error() string {
	return fmt.Sprintf("%s: %s", ErrValidation.Error(), e.Reason)
}

func (e ValidationError) Unwrap() error {
	return ErrValidation
}
