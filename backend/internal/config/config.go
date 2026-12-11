// Package config carga la configuración desde variables de entorno.
package config

import (
	"errors"
	"os"
)

type Config struct {
	DatabaseURL string
	HTTPPort    string
	JWTSecret   string
}

func Load() (Config, error) {
	c := Config{
		DatabaseURL: os.Getenv("DATABASE_URL"),
		HTTPPort:    getenv("HTTP_PORT", "8080"),
		JWTSecret:   os.Getenv("JWT_SECRET"),
	}
	if c.DatabaseURL == "" {
		return c, errors.New("DATABASE_URL is required")
	}
	return c, nil
}

func getenv(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}
