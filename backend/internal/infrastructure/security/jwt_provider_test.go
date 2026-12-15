package security

import (
	"errors"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
)

func TestAccessTokenRoundTrip(t *testing.T) {
	p := NewJWTProvider("secret")
	uid, _ := uuid.NewV7()
	tok, exp, err := p.NewAccessToken(uid)
	if err != nil {
		t.Fatal(err)
	}
	if d := time.Until(exp); d < 14*time.Minute || d > 15*time.Minute {
		t.Fatalf("access ttl = %v", d)
	}
	got, err := p.ParseAccessToken(tok)
	if err != nil || got != uid {
		t.Fatalf("got %v, %v", got, err)
	}
}

func TestRefreshTokenTTLAndUniqueness(t *testing.T) {
	p := NewJWTProvider("secret")
	uid, _ := uuid.NewV7()
	a, exp, _ := p.NewRefreshToken(uid)
	b, _, _ := p.NewRefreshToken(uid)
	if a == b {
		t.Fatal("refresh tokens must be unique")
	}
	if d := time.Until(exp); d < 6*24*time.Hour || d > 7*24*time.Hour {
		t.Fatalf("refresh ttl = %v", d)
	}
	if got, err := p.ParseRefreshToken(a); err != nil || got != uid {
		t.Fatalf("got %v, %v", got, err)
	}
}

func TestRejections(t *testing.T) {
	p := NewJWTProvider("secret")
	uid, _ := uuid.NewV7()
	access, _, _ := p.NewAccessToken(uid)
	refresh, _, _ := p.NewRefreshToken(uid)

	other := NewJWTProvider("other")
	expired := NewJWTProvider("secret")
	expired.now = func() time.Time { return time.Now().Add(-time.Hour) }
	oldTok, _, _ := expired.NewAccessToken(uid)

	none, _ := jwt.NewWithClaims(jwt.SigningMethodNone, claims{Type: typeAccess,
		RegisteredClaims: jwt.RegisteredClaims{Subject: uid.String(), ExpiresAt: jwt.NewNumericDate(time.Now().Add(time.Hour))},
	}).SignedString(jwt.UnsafeAllowNoneSignatureType)

	tests := map[string]func() error{
		"wrong type (refresh as access)": func() error { _, e := p.ParseAccessToken(refresh); return e },
		"wrong type (access as refresh)": func() error { _, e := p.ParseRefreshToken(access); return e },
		"wrong secret":                   func() error { _, e := other.ParseAccessToken(access); return e },
		"expired":                        func() error { _, e := p.ParseAccessToken(oldTok); return e },
		"alg none":                       func() error { _, e := p.ParseAccessToken(none); return e },
		"garbage":                        func() error { _, e := p.ParseAccessToken("x.y.z"); return e },
	}
	for name, f := range tests {
		if err := f(); !errors.Is(err, domain.ErrUnauthorized) {
			t.Errorf("%s: err = %v, want ErrUnauthorized", name, err)
		}
	}
}

func TestWithRefreshSecret_DistinctSecrets(t *testing.T) {
	p := NewJWTProvider("access-secret-32-bytes-minimum!!").
		WithRefreshSecret("refresh-secret-32-bytes-minimum!")
	uid, _ := uuid.NewV7()

	access, _, err := p.NewAccessToken(uid)
	if err != nil {
		t.Fatalf("NewAccessToken: %v", err)
	}
	refresh, _, err := p.NewRefreshToken(uid)
	if err != nil {
		t.Fatalf("NewRefreshToken: %v", err)
	}

	if got, err := p.ParseAccessToken(access); err != nil || got != uid {
		t.Fatalf("ParseAccessToken failed: got=%v err=%v", got, err)
	}
	if got, err := p.ParseRefreshToken(refresh); err != nil || got != uid {
		t.Fatalf("ParseRefreshToken failed: got=%v err=%v", got, err)
	}
	if _, err := p.ParseRefreshToken(access); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("access token accepted as refresh: err=%v", err)
	}
	if _, err := p.ParseAccessToken(refresh); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("refresh token accepted as access: err=%v", err)
	}
}
