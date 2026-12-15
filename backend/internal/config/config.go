// Package config loads runtime configuration from environment variables.
package config

import (
	"errors"
	"os"
)

type Config struct {
	DatabaseURL       string
	HTTPPort          string
	JWTSecret         string
	GoogleClientID    string
	GeminiAPIKey      string
	GeminiVisionModel string
	AppEnv            string
}

func Load() (Config, error) {
	c := Config{
		DatabaseURL:       os.Getenv("DATABASE_URL"),
		HTTPPort:          getenv("HTTP_PORT", "8080"),
		JWTSecret:         os.Getenv("JWT_SECRET"),
		GoogleClientID:    os.Getenv("GOOGLE_CLIENT_ID"),
		GeminiAPIKey:      os.Getenv("GEMINI_API_KEY"),
		GeminiVisionModel: getenv("GEMINI_VISION_MODEL", "gemini-2.5-flash"),
		AppEnv:            getenv("APP_ENV", "development"),
	}
	if c.DatabaseURL == "" {
		return c, errors.New("DATABASE_URL is required")
	}
	if c.JWTSecret == "" {
		return c, errors.New("JWT_SECRET is required")
	}
	return c, nil
}

func getenv(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}
