// Package migrator runs embedded SQL migrations using golang-migrate.
package migrator

import (
	"errors"
	"fmt"
	"net/url"
	"regexp"
	"strings"

	"github.com/golang-migrate/migrate/v4"
	_ "github.com/golang-migrate/migrate/v4/database/postgres"
	"github.com/golang-migrate/migrate/v4/source/iofs"

	"github.com/jajm2797/fitcore/backend/migrations"
)

var dsnCredsPattern = regexp.MustCompile(`([a-zA-Z][a-zA-Z0-9+.-]*://[^:/@\s]+:)([^@\s]+)(@)`)

// Up applies all pending migrations idempotently using pg_advisory_lock.
func Up(databaseURL string) error {
	_, _, err := UpWithVersion(databaseURL)
	return err
}

// UpWithVersion applies all pending migrations and returns the resulting schema version.
func UpWithVersion(databaseURL string) (uint, bool, error) {
	src, err := iofs.New(migrations.FS, ".")
	if err != nil {
		return 0, false, fmt.Errorf("migrations source: %w", SanitizeError(err, databaseURL))
	}
	m, err := migrate.NewWithSourceInstance("iofs", src, databaseURL)
	if err != nil {
		return 0, false, fmt.Errorf("migrate init: %w", SanitizeError(err, databaseURL))
	}
	defer m.Close()

	if err := m.Up(); err != nil && !errors.Is(err, migrate.ErrNoChange) {
		return 0, false, fmt.Errorf("migrate up: %w", SanitizeError(err, databaseURL))
	}

	version, dirty, err := m.Version()
	if err != nil && !errors.Is(err, migrate.ErrNilVersion) {
		return 0, false, fmt.Errorf("migrate version: %w", SanitizeError(err, databaseURL))
	}
	return version, dirty, nil
}

// RedactDSN replaces any embedded password in a database connection string with [REDACTED],
// including passwords containing unescaped special characters.
func RedactDSN(dsn string) string {
	schemeIdx := strings.Index(dsn, "://")
	if schemeIdx < 0 {
		return dsnCredsPattern.ReplaceAllString(dsn, "${1}[REDACTED]${3}")
	}
	rest := dsn[schemeIdx+3:]
	pathOrQueryIdx := strings.IndexAny(rest, "/?")
	authority := rest
	suffix := ""
	if pathOrQueryIdx >= 0 {
		authority = rest[:pathOrQueryIdx]
		suffix = rest[pathOrQueryIdx:]
	}
	atIdx := strings.LastIndex(authority, "@")
	if atIdx < 0 {
		return dsn
	}
	userinfo := authority[:atIdx]
	host := authority[atIdx:]
	colonIdx := strings.Index(userinfo, ":")
	if colonIdx < 0 {
		return dsn
	}
	return dsn[:schemeIdx+3] + userinfo[:colonIdx+1] + "[REDACTED]" + host + suffix
}

// SanitizeError removes embedded credentials from *url.Error and raw DSN substrings.
func SanitizeError(err error, dsns ...string) error {
	if err == nil {
		return nil
	}
	msg := err.Error()

	var urlErr *url.Error
	if errors.As(err, &urlErr) && urlErr.URL != "" {
		msg = strings.ReplaceAll(msg, urlErr.URL, RedactDSN(urlErr.URL))
	}
	for _, dsn := range dsns {
		if dsn != "" {
			msg = strings.ReplaceAll(msg, dsn, RedactDSN(dsn))
			// Also scrub raw password if a parser extracted it separately.
			if pass := extractPassword(dsn); pass != "" {
				msg = strings.ReplaceAll(msg, pass, "[REDACTED]")
			}
		}
	}
	msg = dsnCredsPattern.ReplaceAllString(msg, "${1}[REDACTED]${3}")
	return errors.New(msg)
}

func extractPassword(dsn string) string {
	schemeIdx := strings.Index(dsn, "://")
	if schemeIdx < 0 {
		return ""
	}
	rest := dsn[schemeIdx+3:]
	if idx := strings.IndexAny(rest, "/?"); idx >= 0 {
		rest = rest[:idx]
	}
	atIdx := strings.LastIndex(rest, "@")
	if atIdx < 0 {
		return ""
	}
	userinfo := rest[:atIdx]
	colonIdx := strings.Index(userinfo, ":")
	if colonIdx < 0 || colonIdx+1 >= len(userinfo) {
		return ""
	}
	return userinfo[colonIdx+1:]
}
