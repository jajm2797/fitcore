package health_test

import (
	"context"
	"errors"
	"testing"

	app "github.com/jajm2797/fitcore/backend/internal/application/health"
)

type fakeRepo struct{ err error }

func (f fakeRepo) Ping(context.Context) error { return f.err }

func TestCheck(t *testing.T) {
	tests := []struct {
		name string
		err  error
		want bool
	}{
		{"db up", nil, true},
		{"db down", errors.New("boom"), false},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := app.NewCheckUseCase(fakeRepo{err: tt.err}).Check(context.Background())
			if got.Database != tt.want || got.Healthy() != tt.want {
				t.Fatalf("database = %v, want %v", got.Database, tt.want)
			}
		})
	}
}
