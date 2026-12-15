// Package config loads runtime configuration from environment variables.
package config

import (
	"errors"
	"os"
	"strings"
)

// Config holds runtime settings loaded from environment variables.
type Config struct {
	DatabaseURL          string
	DirectDatabaseURL    string
	HTTPPort             string
	JWTSecret            string
	JWTRefreshSecret     string
	GoogleClientID       string
	GeminiAPIKey         string
	GeminiVisionModel    string
	AppEnv               string
	AutoMigrateOnStartup bool
}

// Load reads and validates required environment variables.
func Load() (Config, error) {
	jwtSecret := firstNonEmpty("JWT_ACCESS_SECRET", "JWT_SECRET")
	jwtRefreshSecret := firstNonEmpty("JWT_REFRESH_SECRET", "JWT_ACCESS_SECRET", "JWT_SECRET")

	c := Config{
		DatabaseURL:          os.Getenv("DATABASE_URL"),
		DirectDatabaseURL:    os.Getenv("DIRECT_DATABASE_URL"),
		HTTPPort:             firstNonEmpty("PORT", "APP_PORT", "HTTP_PORT", "8080"),
		JWTSecret:            jwtSecret,
		JWTRefreshSecret:     jwtRefreshSecret,
		GoogleClientID:       firstNonEmpty("GOOGLE_SERVER_CLIENT_ID", "GOOGLE_CLIENT_ID"),
		GeminiAPIKey:         os.Getenv("GEMINI_API_KEY"),
		GeminiVisionModel:    getenv("GEMINI_VISION_MODEL", "gemini-3.5-flash-lite"),
		AppEnv:               getenv("APP_ENV", "development"),
		AutoMigrateOnStartup: strings.EqualFold(os.Getenv("AUTO_MIGRATE_ON_STARTUP"), "true"),
	}
	if c.DatabaseURL == "" {
		return c, errors.New("DATABASE_URL is required")
	}
	if c.JWTSecret == "" {
		return c, errors.New("JWT_ACCESS_SECRET or JWT_SECRET is required")
	}
	return c, nil
}

func getenv(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func firstNonEmpty(keysOrDefault ...string) string {
	if len(keysOrDefault) == 0 {
		return ""
	}
	for i := 0; i < len(keysOrDefault)-1; i++ {
		if v := os.Getenv(keysOrDefault[i]); v != "" {
			return v
		}
	}
	last := keysOrDefault[len(keysOrDefault)-1]
	if v := os.Getenv(last); v != "" {
		return v
	}
	if last == "8080" {
		return last
	}
	return ""
}
