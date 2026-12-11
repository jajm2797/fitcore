package model

import (
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"

	"github.com/jajm2797/fitcore/backend/internal/domain/entity"
)

func TestUserModelMapping(t *testing.T) {
	typ := reflect.TypeOf(UserModel{})
	cases := map[string]string{
		"AuthProvider": "default:'google'",
		"GoogleSub":    "uniqueIndex",
	}
	for field, want := range cases {
		f, _ := typ.FieldByName(field)
		if !strings.Contains(f.Tag.Get("gorm"), want) {
			t.Errorf("%s tag %q missing %q", field, f.Tag.Get("gorm"), want)
		}
	}
	if (UserModel{}).TableName() != "users" || (RefreshTokenModel{}).TableName() != "refresh_tokens" {
		t.Error("table names")
	}
}

func TestUserMappersRoundTrip(t *testing.T) {
	id, _ := uuid.NewV7()
	avatar, sub := "http://a/1.png", "sub-1"
	now := time.Now().UTC().Truncate(time.Second)
	in := &entity.User{
		ID: id, Email: "a@b.c", FullName: "A", AvatarURL: &avatar,
		AuthProvider: entity.AuthProviderGoogle, GoogleSub: &sub, CreatedAt: now, UpdatedAt: now,
	}

	m := UserFromDomain(in)
	if m.ID != id || m.AuthProvider != "google" || *m.GoogleSub != "sub-1" {
		t.Fatalf("FromDomain: %+v", m)
	}
	if out := m.ToDomain(); !reflect.DeepEqual(in, out) {
		t.Fatalf("round trip mismatch:\n in=%+v\nout=%+v", in, out)
	}

	var m2 UserModel
	m2.FromDomain(in)
	if m2.ID != id {
		t.Fatal("method FromDomain")
	}
}

func TestUserModelGeneratesUUIDv7BeforeCreate(t *testing.T) {
	m := UserFromDomain(&entity.User{Email: "a@b.c"}) // ID nil
	if err := m.BeforeCreate(nil); err != nil {
		t.Fatal(err)
	}
	if m.ID.Version() != 7 {
		t.Fatalf("version = %d", m.ID.Version())
	}
}
