package handler

import (
	"context"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	appanalytics "github.com/jajm2797/fitcore/backend/internal/application/analytics"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/httpx"
	"github.com/jajm2797/fitcore/backend/internal/interfaces/http/middleware"
)

type progressPhotoLister interface {
	Execute(ctx context.Context, userID uuid.UUID) ([]entity.ProgressPhoto, error)
}

type progressPhotoCreator interface {
	Execute(ctx context.Context, in appanalytics.CreateProgressPhotoInput) (*entity.ProgressPhoto, error)
}

type progressPhotoDeleter interface {
	Execute(ctx context.Context, userID, photoID uuid.UUID) error
}

// ProgressPhotosHandler exposes metadata-only CRUD endpoints for local private progress photos.
type ProgressPhotosHandler struct {
	list   progressPhotoLister
	create progressPhotoCreator
	delete progressPhotoDeleter
}

// NewProgressPhotosHandler constructs a ProgressPhotosHandler.
func NewProgressPhotosHandler(
	list progressPhotoLister,
	create progressPhotoCreator,
	delete progressPhotoDeleter,
) *ProgressPhotosHandler {
	return &ProgressPhotosHandler{
		list:   list,
		create: create,
		delete: delete,
	}
}

type progressPhotoDTO struct {
	ID               string    `json:"id"`
	UserID           string    `json:"user_id"`
	FileName         string    `json:"file_name"`
	Category         string    `json:"category"`
	WeightKgSnapshot *float64  `json:"weight_kg_snapshot,omitempty"`
	TakenAt          time.Time `json:"taken_at"`
	CreatedAt        time.Time `json:"created_at"`
}

func toProgressPhotoDTO(p entity.ProgressPhoto) progressPhotoDTO {
	return progressPhotoDTO{
		ID:               p.ID.String(),
		UserID:           p.UserID.String(),
		FileName:         p.FileName,
		Category:         string(p.Category),
		WeightKgSnapshot: p.WeightKgSnapshot,
		TakenAt:          p.TakenAt,
		CreatedAt:        p.CreatedAt,
	}
}

// List handles GET /api/v1/progress/photos.
func (h *ProgressPhotosHandler) List(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	photos, err := h.list.Execute(r.Context(), userID)
	if err != nil {
		writeDomainError(w, err)
		return
	}

	items := make([]progressPhotoDTO, 0, len(photos))
	for _, p := range photos {
		items = append(items, toProgressPhotoDTO(p))
	}
	httpx.WriteJSON(w, http.StatusOK, map[string]any{"photos": items})
}

// Create handles POST /api/v1/progress/photos.
func (h *ProgressPhotosHandler) Create(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	var req struct {
		FileName         string   `json:"file_name"`
		Category         string   `json:"category"`
		WeightKgSnapshot *float64 `json:"weight_kg_snapshot"`
		TakenAt          *string  `json:"taken_at"`
	}
	if !decode(w, r, &req) {
		return
	}

	var takenAt *time.Time
	if req.TakenAt != nil && strings.TrimSpace(*req.TakenAt) != "" {
		parsed, err := time.Parse(time.RFC3339, strings.TrimSpace(*req.TakenAt))
		if err != nil {
			httpx.WriteError(w, http.StatusBadRequest, "bad_request", "taken_at must be RFC3339 timestamp")
			return
		}
		takenAt = &parsed
	}

	created, err := h.create.Execute(r.Context(), appanalytics.CreateProgressPhotoInput{
		UserID:           userID,
		FileName:         req.FileName,
		Category:         entity.ProgressPhotoCategory(strings.TrimSpace(req.Category)),
		WeightKgSnapshot: req.WeightKgSnapshot,
		TakenAt:          takenAt,
	})
	if err != nil {
		writeDomainError(w, err)
		return
	}

	httpx.WriteJSON(w, http.StatusCreated, toProgressPhotoDTO(*created))
}

// Delete handles DELETE /api/v1/progress/photos/{id}.
func (h *ProgressPhotosHandler) Delete(w http.ResponseWriter, r *http.Request) {
	userID, ok := middleware.UserIDFromContext(r.Context())
	if !ok {
		httpx.WriteError(w, http.StatusUnauthorized, "unauthorized", "unauthenticated")
		return
	}

	photoID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpx.WriteError(w, http.StatusBadRequest, "bad_request", "invalid photo id")
		return
	}

	if err := h.delete.Execute(r.Context(), userID, photoID); err != nil {
		writeDomainError(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}
