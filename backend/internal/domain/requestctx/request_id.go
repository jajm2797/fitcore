// Package requestctx provides framework-agnostic context helpers for request correlation.
package requestctx

import "context"

type reqIDKey struct{}

// WithRequestID stores a correlation request ID in ctx.
func WithRequestID(ctx context.Context, id string) context.Context {
	if id == "" {
		return ctx
	}
	return context.WithValue(ctx, reqIDKey{}, id)
}

// RequestIDFromContext retrieves the correlation request ID from ctx, if present.
func RequestIDFromContext(ctx context.Context) string {
	id, _ := ctx.Value(reqIDKey{}).(string)
	return id
}
