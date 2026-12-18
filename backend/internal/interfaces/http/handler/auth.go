package handler

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/auth"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type googleAuthenticator interface {
	Execute(ctx context.Context, idToken string) (*auth.Session, error)
}

type sessionRefresher interface {
	Execute(ctx context.Context, refreshToken string) (*auth.Session, error)
}

type currentUserGetter interface {
	Execute(ctx context.Context, id uuid.UUID) (*entity.User, error)
}

// AuthHandler exposes Google Sign-In authentication and JWT session refresh endpoints.
type AuthHandler struct {
	google  googleAuthenticator
	refresh sessionRefresher
}

// NewAuthHandler constructs an AuthHandler.
func NewAuthHandler(g googleAuthenticator, r sessionRefresher) *AuthHandler {
	return &AuthHandler{google: g, refresh: r}
}

type userDTO struct {
	ID           string    `json:"id"`
	Email        string    `json:"email"`
	FullName     string    `json:"full_name"`
	AvatarURL    *string   `json:"avatar_url"`
	AuthProvider string    `json:"auth_provider"`
	CreatedAt    time.Time `json:"created_at"`
}

func toUserDTO(u *entity.User) userDTO {
	return userDTO{
		ID: u.ID.String(), Email: u.Email, FullName: u.FullName, AvatarURL: u.AvatarURL,
		AuthProvider: string(u.AuthProvider), CreatedAt: u.CreatedAt,
	}
}

type sessionDTO struct {
	AccessToken      string    `json:"access_token"`
	AccessExpiresAt  time.Time `json:"access_expires_at"`
	RefreshToken     string    `json:"refresh_token"`
	RefreshExpiresAt time.Time `json:"refresh_expires_at"`
	User             userDTO   `json:"user"`
}

func toSessionDTO(s *auth.Session) sessionDTO {
	return sessionDTO{
		AccessToken: s.AccessToken, AccessExpiresAt: s.AccessExpiresAt,
		RefreshToken: s.RefreshToken, RefreshExpiresAt: s.RefreshExpiresAt,
		User: toUserDTO(s.User),
	}
}

// Google authenticates a Google ID token and returns a new FitCore JWT session.
func (h *AuthHandler) Google(w http.ResponseWriter, r *http.Request) {
	var req struct {
		IDToken string `json:"id_token"`
	}
	if !decode(w, r, &req) {
		return
	}
	if req.IDToken == "" {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "id_token is required")
		return
	}
	s, err := h.google.Execute(r.Context(), req.IDToken)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toSessionDTO(s))
}

// Refresh rotates a valid refresh token and issues a new JWT session pair.
func (h *AuthHandler) Refresh(w http.ResponseWriter, r *http.Request) {
	var req struct {
		RefreshToken string `json:"refresh_token"`
	}
	if !decode(w, r, &req) {
		return
	}
	if req.RefreshToken == "" {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "refresh_token is required")
		return
	}
	s, err := h.refresh.Execute(r.Context(), req.RefreshToken)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toSessionDTO(s))
}

// UserHandler exposes the authenticated user's profile.
type UserHandler struct{ me currentUserGetter }

// NewUserHandler constructs a UserHandler.
func NewUserHandler(me currentUserGetter) *UserHandler { return &UserHandler{me: me} }

// Me returns the profile of the currently authenticated user.
func (h *UserHandler) Me(w http.ResponseWriter, r *http.Request) {
	id, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}
	u, err := h.me.Execute(r.Context(), id)
	if err != nil {
		writeDomainError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, toUserDTO(u))
}

func decode(w http.ResponseWriter, r *http.Request, dst any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, 1<<20)
	if err := json.NewDecoder(r.Body).Decode(dst); err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid JSON body")
		return false
	}
	return true
}

func writeDomainError(w http.ResponseWriter, err error) {
	var valErr domain.ValidationError
	switch {
	case errors.As(err, &valErr):
		httpx.WriteError(w, http.StatusBadRequest, "validation_error", valErr.Reason)
	case errors.Is(err, domain.ErrValidation):
		httpx.WriteError(w, http.StatusBadRequest, "validation_error", "invalid input")
	case errors.Is(err, domain.ErrInvalidGoogleToken):
		httpx.WriteError(w, http.StatusUnauthorized, "invalid_google_token", "invalid google token")
	case errors.Is(err, domain.ErrUnauthorized), errors.Is(err, domain.ErrInvalidCredentials):
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthorized")
	case errors.Is(err, domain.ErrUserNotFound):
		httpx.WriteError(w, http.StatusNotFound, "user_not_found", "user not found")
	case errors.Is(err, domain.ErrBiometricsNotFound):
		httpx.WriteError(w, http.StatusNotFound, "biometrics_not_found", "biometrics profile not found")
	case errors.Is(err, domain.ErrWeightLogNotFound):
		httpx.WriteError(w, http.StatusNotFound, "weight_log_not_found", "weight log not found")
	case errors.Is(err, domain.ErrMealLogNotFound):
		httpx.WriteError(w, http.StatusNotFound, "meal_log_not_found", "meal log not found")
	case errors.Is(err, domain.ErrFavoriteMealNotFound):
		httpx.WriteError(w, http.StatusNotFound, "favorite_meal_not_found", "favorite meal not found")
	case errors.Is(err, domain.ErrWaterReminderNotFound):
		httpx.WriteError(w, http.StatusNotFound, "water_reminder_not_found", "water reminder not found")
	case errors.Is(err, domain.ErrRecipeNotFound):
		httpx.WriteError(w, http.StatusNotFound, "recipe_not_found", "recipe not found")
	case errors.Is(err, domain.ErrActivityLogNotFound):
		httpx.WriteError(w, http.StatusNotFound, "activity_log_not_found", "activity log not found")
	case errors.Is(err, domain.ErrProgressPhotoNotFound):
		httpx.WriteError(w, http.StatusNotFound, "progress_photo_not_found", "progress photo not found")
	case errors.Is(err, domain.ErrExerciseNotFound):
		httpx.WriteError(w, http.StatusNotFound, "exercise_not_found", "exercise not found")
	case errors.Is(err, domain.ErrRoutineNotFound):
		httpx.WriteError(w, http.StatusNotFound, "routine_not_found", "routine not found")
	case errors.Is(err, domain.ErrWorkoutSessionNotFound):
		httpx.WriteError(w, http.StatusNotFound, "workout_session_not_found", "workout session not found")
	case errors.Is(err, domain.ErrWorkoutSessionFinished):
		httpx.WriteError(w, http.StatusConflict, "workout_session_finished", "workout session already finished")
	case errors.Is(err, domain.ErrSpinningSessionNotFound):
		httpx.WriteError(w, http.StatusNotFound, "spinning_session_not_found", "spinning session not found")
	case errors.Is(err, domain.ErrHealthMetricNotFound):
		httpx.WriteError(w, http.StatusNotFound, "health_metric_not_found", "health daily metric not found")
	case errors.Is(err, domain.ErrAIServiceUnavailable):
		httpx.WriteError(w, http.StatusServiceUnavailable, "ai_service_unavailable", "AI food estimation is not configured")
	case errors.Is(err, domain.ErrAIEstimationFailed):
		httpx.WriteError(w, http.StatusBadGateway, "ai_estimation_failed", "AI food estimation failed")
	default:
		slog.Error("unhandled error", "err", err)
		httpx.WriteError(w, http.StatusInternalServerError, "internal", "internal server error")
	}
}
