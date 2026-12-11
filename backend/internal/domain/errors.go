// Package domain define los errores tipados compartidos por todas las capas.
package domain

import "errors"

var (
	ErrUserNotFound       = errors.New("user not found")
	ErrInvalidCredentials = errors.New("invalid credentials")
	ErrInvalidGoogleToken = errors.New("invalid google token")
	ErrUnauthorized       = errors.New("unauthorized")
)
