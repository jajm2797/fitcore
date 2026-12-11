package auth_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/application/auth"
	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/security"
)

// ---- fakes ----

type fakeVerifier struct {
	claims auth.GoogleClaims
	err    error
}

func (f fakeVerifier) Verify(context.Context, string) (auth.GoogleClaims, error) {
	return f.claims, f.err
}

type fakeUsers struct{ byID map[uuid.UUID]*entity.User }

func newFakeUsers() *fakeUsers { return &fakeUsers{byID: map[uuid.UUID]*entity.User{}} }

func (f *fakeUsers) find(pred func(*entity.User) bool) (*entity.User, error) {
	for _, u := range f.byID {
		if pred(u) {
			c := *u
			return &c, nil
		}
	}
	return nil, domain.ErrUserNotFound
}
func (f *fakeUsers) FindByID(_ context.Context, id uuid.UUID) (*entity.User, error) {
	return f.find(func(u *entity.User) bool { return u.ID == id })
}
func (f *fakeUsers) FindByEmail(_ context.Context, e string) (*entity.User, error) {
	return f.find(func(u *entity.User) bool { return u.Email == e })
}
func (f *fakeUsers) FindByGoogleSub(_ context.Context, s string) (*entity.User, error) {
	return f.find(func(u *entity.User) bool { return u.GoogleSub != nil && *u.GoogleSub == s })
}
func (f *fakeUsers) Create(_ context.Context, u *entity.User) error {
	c := *u
	f.byID[u.ID] = &c
	return nil
}
func (f *fakeUsers) Update(_ context.Context, u *entity.User) error {
	c := *u
	f.byID[u.ID] = &c
	return nil
}

type fakeRefresh struct {
	byHash map[string]*entity.RefreshToken
}

func newFakeRefresh() *fakeRefresh { return &fakeRefresh{byHash: map[string]*entity.RefreshToken{}} }
func (f *fakeRefresh) Create(_ context.Context, t *entity.RefreshToken) error {
	c := *t
	f.byHash[t.TokenHash] = &c
	return nil
}
func (f *fakeRefresh) FindByHash(_ context.Context, h string) (*entity.RefreshToken, error) {
	if t, ok := f.byHash[h]; ok {
		c := *t
		return &c, nil
	}
	return nil, domain.ErrUnauthorized
}
func (f *fakeRefresh) Revoke(_ context.Context, id uuid.UUID, at time.Time) error {
	for _, t := range f.byHash {
		if t.ID == id && t.RevokedAt == nil {
			t.RevokedAt = &at
			return nil
		}
	}
	return domain.ErrUnauthorized
}

var claims = auth.GoogleClaims{Sub: "sub-1", Email: "ana@example.com", FullName: "Ana", AvatarURL: "http://a/1.png"}

// ---- AuthenticateWithGoogle ----

func TestAuthenticate_CreatesUserWithUUIDv7AndStoresRefreshHash(t *testing.T) {
	users, refresh := newFakeUsers(), newFakeRefresh()
	uc := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, security.NewJWTProvider("s"))

	s, err := uc.Execute(context.Background(), "idtok")
	if err != nil {
		t.Fatal(err)
	}
	if s.User.ID.Version() != 7 {
		t.Fatalf("uuid version = %d", s.User.ID.Version())
	}
	if s.User.AuthProvider != entity.AuthProviderGoogle || *s.User.GoogleSub != "sub-1" {
		t.Fatalf("bad user %+v", s.User)
	}
	if s.AccessToken == "" || s.RefreshToken == "" {
		t.Fatal("missing tokens")
	}
	if _, ok := refresh.byHash[auth.HashToken(s.RefreshToken)]; !ok {
		t.Fatal("refresh hash not stored")
	}
	if _, ok := refresh.byHash[s.RefreshToken]; ok {
		t.Fatal("raw refresh token must not be stored")
	}
}

func TestAuthenticate_ExistingUserUpdatesProfile(t *testing.T) {
	users, refresh := newFakeUsers(), newFakeRefresh()
	uc := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, security.NewJWTProvider("s"))
	first, _ := uc.Execute(context.Background(), "t")

	changed := claims
	changed.FullName, changed.AvatarURL = "Ana María", "http://a/2.png"
	uc = auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: changed}, users, refresh, security.NewJWTProvider("s"))
	second, err := uc.Execute(context.Background(), "t")
	if err != nil {
		t.Fatal(err)
	}
	if second.User.ID != first.User.ID || len(users.byID) != 1 {
		t.Fatal("must reuse the same user")
	}
	if second.User.FullName != "Ana María" || *second.User.AvatarURL != "http://a/2.png" {
		t.Fatalf("profile not updated: %+v", second.User)
	}
}

func TestAuthenticate_LinksGoogleSubToExistingEmailUser(t *testing.T) {
	users := newFakeUsers()
	id, _ := uuid.NewV7()
	users.byID[id] = &entity.User{ID: id, Email: claims.Email, FullName: "Old", AuthProvider: entity.AuthProviderLocal}
	uc := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, newFakeRefresh(), security.NewJWTProvider("s"))

	s, err := uc.Execute(context.Background(), "t")
	if err != nil || s.User.ID != id || s.User.GoogleSub == nil || *s.User.GoogleSub != "sub-1" {
		t.Fatalf("got %+v, %v", s, err)
	}
}

func TestAuthenticate_InvalidToken(t *testing.T) {
	uc := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{err: domain.ErrInvalidGoogleToken}, newFakeUsers(), newFakeRefresh(), security.NewJWTProvider("s"))
	if _, err := uc.Execute(context.Background(), "bad"); !errors.Is(err, domain.ErrInvalidGoogleToken) {
		t.Fatalf("err = %v", err)
	}
	if _, err := uc.Execute(context.Background(), ""); !errors.Is(err, domain.ErrInvalidGoogleToken) {
		t.Fatalf("empty token err = %v", err)
	}
}

// ---- RefreshSession ----

func TestRefreshSession_RotatesAndRejectsReuse(t *testing.T) {
	users, refresh, jwtp := newFakeUsers(), newFakeRefresh(), security.NewJWTProvider("s")
	login, _ := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, jwtp).Execute(context.Background(), "t")
	uc := auth.NewRefreshSessionUseCase(users, refresh, jwtp)

	next, err := uc.Execute(context.Background(), login.RefreshToken)
	if err != nil {
		t.Fatal(err)
	}
	if next.RefreshToken == login.RefreshToken || next.User.ID != login.User.ID {
		t.Fatal("refresh token must rotate")
	}
	if _, err := uc.Execute(context.Background(), login.RefreshToken); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("reuse err = %v, want ErrUnauthorized", err)
	}
	if _, err := uc.Execute(context.Background(), next.RefreshToken); err != nil {
		t.Fatalf("new token should work: %v", err)
	}
}

func TestRefreshSession_RejectsAccessTokenAndUnknown(t *testing.T) {
	users, refresh, jwtp := newFakeUsers(), newFakeRefresh(), security.NewJWTProvider("s")
	login, _ := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, jwtp).Execute(context.Background(), "t")
	uc := auth.NewRefreshSessionUseCase(users, refresh, jwtp)

	if _, err := uc.Execute(context.Background(), login.AccessToken); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("access-as-refresh err = %v", err)
	}
	stray, _, _ := jwtp.NewRefreshToken(login.User.ID) // signed but never stored
	if _, err := uc.Execute(context.Background(), stray); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("unknown token err = %v", err)
	}
}

type racingRefreshRepo struct {
	*fakeRefresh
	onFind func(t *entity.RefreshToken)
}

func (r *racingRefreshRepo) FindByHash(ctx context.Context, h string) (*entity.RefreshToken, error) {
	tok, err := r.fakeRefresh.FindByHash(ctx, h)
	if err == nil && r.onFind != nil {
		r.onFind(tok)
	}
	return tok, err
}

func TestRefreshToken_RevokeAlreadyRevokedReturnsUnauthorized(t *testing.T) {
	ctx := context.Background()
	users, refresh, jwtp := newFakeUsers(), newFakeRefresh(), security.NewJWTProvider("s")
	login, err := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, jwtp).Execute(ctx, "t")
	if err != nil {
		t.Fatal(err)
	}

	stored, err := refresh.FindByHash(ctx, auth.HashToken(login.RefreshToken))
	if err != nil {
		t.Fatal(err)
	}
	if err := refresh.Revoke(ctx, stored.ID, time.Now().UTC()); err != nil {
		t.Fatalf("first revoke failed: %v", err)
	}
	if err := refresh.Revoke(ctx, stored.ID, time.Now().UTC()); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("second revoke err = %v, want ErrUnauthorized", err)
	}

	// Simulate concurrent refresh where another request revokes the token after FindByHash succeeds.
	login2, err := auth.NewAuthenticateWithGoogleUseCase(fakeVerifier{claims: claims}, users, refresh, jwtp).Execute(ctx, "t")
	if err != nil {
		t.Fatal(err)
	}
	racedRepo := &racingRefreshRepo{
		fakeRefresh: refresh,
		onFind: func(tok *entity.RefreshToken) {
			_ = refresh.Revoke(ctx, tok.ID, time.Now().UTC())
		},
	}
	uc := auth.NewRefreshSessionUseCase(users, racedRepo, jwtp)
	if _, err := uc.Execute(ctx, login2.RefreshToken); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("concurrent revoke race err = %v, want ErrUnauthorized", err)
	}
}

// ---- GetCurrentUser ----

func TestGetCurrentUser(t *testing.T) {
	users := newFakeUsers()
	id, _ := uuid.NewV7()
	users.byID[id] = &entity.User{ID: id, Email: "x@y.z"}
	uc := auth.NewGetCurrentUserUseCase(users)

	if u, err := uc.Execute(context.Background(), id); err != nil || u.ID != id {
		t.Fatalf("got %v, %v", u, err)
	}
	if _, err := uc.Execute(context.Background(), uuid.New()); !errors.Is(err, domain.ErrUserNotFound) {
		t.Fatalf("err = %v", err)
	}
}
