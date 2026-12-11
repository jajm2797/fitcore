// Package health implementa el caso de uso de chequeo de salud.
package health

import (
	"context"
	"time"

	domain "github.com/jajm2797/fitcore/backend/internal/domain/health"
)

// UseCase define el contrato consumido por la capa de interfaces.
type UseCase interface {
	Check(ctx context.Context) domain.Status
}

type checkUseCase struct {
	repo domain.Repository
	now  func() time.Time
}

// NewCheckUseCase construye el caso de uso con sus dependencias inyectadas.
func NewCheckUseCase(repo domain.Repository) UseCase {
	return &checkUseCase{repo: repo, now: time.Now}
}

func (u *checkUseCase) Check(ctx context.Context) domain.Status {
	ctx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel()

	return domain.Status{
		Service:   "fitcore-api",
		Database:  u.repo.Ping(ctx) == nil,
		CheckedAt: u.now().UTC(),
	}
}
