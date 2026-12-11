//go:build tools

// Package infrastructure fija dependencias que se usarán en próximos sprints
// (Google Sign-In, JWT y Gemini) para que permanezcan en go.mod.
package infrastructure

import (
	_ "github.com/golang-jwt/jwt/v5"
	_ "google.golang.org/api/idtoken"
	_ "google.golang.org/genai"
)
