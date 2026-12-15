package migrator

import (
	"errors"
	"net/url"
	"strings"
	"testing"
)

func TestSanitizeError_RedactsSpecialCharacterPasswords(t *testing.T) {
	rawPass := "p@ss/w#rd%1!"
	rawDSN := "postgres://fitcore:" + rawPass + "@ep-cool.us-east-2.aws.neon.tech/fitcore?sslmode=require"

	t.Run("raw DSN substring", func(t *testing.T) {
		err := errors.New("dial failed for " + rawDSN + ": timeout")
		sanitized := SanitizeError(err, rawDSN)
		if strings.Contains(sanitized.Error(), rawPass) {
			t.Fatalf("password leaked in sanitized error: %s", sanitized.Error())
		}
		if !strings.Contains(sanitized.Error(), "fitcore:[REDACTED]@") {
			t.Fatalf("expected [REDACTED] in sanitized error: %s", sanitized.Error())
		}
	})

	t.Run("url.Error wrapping", func(t *testing.T) {
		uErr := &url.Error{
			Op:  "parse",
			URL: rawDSN,
			Err: errors.New("invalid port"),
		}
		sanitized := SanitizeError(uErr, rawDSN)
		if strings.Contains(sanitized.Error(), rawPass) {
			t.Fatalf("password leaked in url.Error: %s", sanitized.Error())
		}
		if !strings.Contains(sanitized.Error(), "[REDACTED]") {
			t.Fatalf("expected [REDACTED] in url.Error: %s", sanitized.Error())
		}
	})
}
