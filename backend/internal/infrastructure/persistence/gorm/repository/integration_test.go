package repository_test

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain"
	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
	gormdb "github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm"
	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/gorm/repository"
)

// Requiere TEST_DATABASE_URL apuntando a una BD migrada; se omite si no está definida.
func TestPostgresRepositories(t *testing.T) {
	dsn := os.Getenv("TEST_DATABASE_URL")
	if dsn == "" {
		t.Skip("TEST_DATABASE_URL not set")
	}
	db, err := gormdb.Open(dsn)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	users := repository.NewPostgresUserRepository(db)
	tokens := repository.NewPostgresRefreshTokenRepository(db)

	// ID vacío: BeforeCreate debe asignar un UUIDv7.
	sub := "it-" + uuid.NewString()
	u := &entity.User{Email: sub + "@example.com", FullName: "IT", AuthProvider: entity.AuthProviderGoogle, GoogleSub: &sub}
	if err := users.Create(ctx, u); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Exec("DELETE FROM users WHERE id = ?", u.ID) })
	if u.ID.Version() != 7 {
		t.Fatalf("uuid version = %d", u.ID.Version())
	}

	for name, find := range map[string]func() (*entity.User, error){
		"id":    func() (*entity.User, error) { return users.FindByID(ctx, u.ID) },
		"email": func() (*entity.User, error) { return users.FindByEmail(ctx, u.Email) },
		"sub":   func() (*entity.User, error) { return users.FindByGoogleSub(ctx, sub) },
	} {
		got, err := find()
		if err != nil || got.ID != u.ID {
			t.Fatalf("find by %s: %v %v", name, got, err)
		}
	}
	if _, err := users.FindByID(ctx, uuid.New()); !errors.Is(err, domain.ErrUserNotFound) {
		t.Fatalf("err = %v", err)
	}

	u.FullName = "Renamed"
	if err := users.Update(ctx, u); err != nil {
		t.Fatal(err)
	}
	if got, _ := users.FindByID(ctx, u.ID); got.FullName != "Renamed" {
		t.Fatal("update not persisted")
	}

	rt := &entity.RefreshToken{UserID: u.ID, TokenHash: "h-" + uuid.NewString(), ExpiresAt: time.Now().Add(time.Hour), CreatedAt: time.Now()}
	if err := tokens.Create(ctx, rt); err != nil || rt.ID.Version() != 7 {
		t.Fatalf("create token: %v (v%d)", err, rt.ID.Version())
	}
	if err := tokens.Revoke(ctx, rt.ID, time.Now()); err != nil {
		t.Fatal(err)
	}
	if err := tokens.Revoke(ctx, rt.ID, time.Now()); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("second revoke err = %v, want ErrUnauthorized", err)
	}
	got, err := tokens.FindByHash(ctx, rt.TokenHash)
	if err != nil || got.RevokedAt == nil || got.Usable(time.Now()) {
		t.Fatalf("revoked token: %+v %v", got, err)
	}
	if _, err := tokens.FindByHash(ctx, "nope"); !errors.Is(err, domain.ErrUnauthorized) {
		t.Fatalf("err = %v", err)
	}
}
