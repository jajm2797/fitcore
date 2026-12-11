// Package repository contiene los adaptadores GORM que implementan puertos del dominio.
package repository

import (
	"context"

	"gorm.io/gorm"

	domain "github.com/jajm2797/fitcore/backend/internal/domain/health"
)

type healthRepository struct{ db *gorm.DB }

// NewHealthRepository crea el adaptador del puerto health.Repository.
func NewHealthRepository(db *gorm.DB) domain.Repository {
	return &healthRepository{db: db}
}

func (r *healthRepository) Ping(ctx context.Context) error {
	sqlDB, err := r.db.DB()
	if err != nil {
		return err
	}
	return sqlDB.PingContext(ctx)
}
