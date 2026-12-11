package security

import (
	"context"
	"fmt"

	"google.golang.org/api/idtoken"

	"github.com/jajm2797/fitcore/backend/internal/application/auth"
	"github.com/jajm2797/fitcore/backend/internal/domain"
)

// GoogleTokenVerifier valida id_tokens de Google contra el client ID configurado.
type GoogleTokenVerifier struct{ clientID string }

var _ auth.GoogleTokenVerifier = (*GoogleTokenVerifier)(nil)

func NewGoogleTokenVerifier(clientID string) *GoogleTokenVerifier {
	return &GoogleTokenVerifier{clientID: clientID}
}

func (v *GoogleTokenVerifier) Verify(ctx context.Context, idToken string) (auth.GoogleClaims, error) {
	if v.clientID == "" {
		return auth.GoogleClaims{}, fmt.Errorf("%w: GOOGLE_CLIENT_ID not configured", domain.ErrInvalidGoogleToken)
	}
	payload, err := idtoken.Validate(ctx, idToken, v.clientID)
	if err != nil {
		return auth.GoogleClaims{}, fmt.Errorf("%w: %v", domain.ErrInvalidGoogleToken, err)
	}

	str := func(k string) string { s, _ := payload.Claims[k].(string); return s }
	verified, _ := payload.Claims["email_verified"].(bool)
	c := auth.GoogleClaims{
		Sub:       payload.Subject,
		Email:     str("email"),
		FullName:  str("name"),
		AvatarURL: str("picture"),
	}
	if c.Sub == "" || c.Email == "" || !verified {
		return auth.GoogleClaims{}, fmt.Errorf("%w: missing sub or unverified email", domain.ErrInvalidGoogleToken)
	}
	if c.FullName == "" {
		c.FullName = c.Email
	}
	return c, nil
}
