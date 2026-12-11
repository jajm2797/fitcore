package model

import "testing"

func TestBeforeCreateAssignsUUIDv7(t *testing.T) {
	var b Base
	if err := b.BeforeCreate(nil); err != nil {
		t.Fatal(err)
	}
	if v := b.ID.Version(); v != 7 {
		t.Fatalf("uuid version = %d, want 7", v)
	}
	first := b.ID
	if err := b.BeforeCreate(nil); err != nil || b.ID != first {
		t.Fatal("must not overwrite existing ID")
	}
}
