// Package health contiene el dominio puro del chequeo de salud del sistema.
package health

import (
	"context"
	"time"
)

// Status describe el estado de salud del servicio y sus dependencias.
type Status struct {
	Service   string
	Database  bool
	CheckedAt time.Time
}

// Healthy indica si todas las dependencias críticas responden.
func (s Status) Healthy() bool { return s.Database }

// Repository es el puerto de salida para verificar la persistencia.
type Repository interface {
	Ping(ctx context.Context) error
}
