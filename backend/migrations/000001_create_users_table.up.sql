CREATE TABLE IF NOT EXISTS users (
    id            UUID PRIMARY KEY, -- UUIDv7 generado por la aplicación (sin DEFAULT)
    email         VARCHAR(255) NOT NULL UNIQUE,
    full_name     VARCHAR(255) NOT NULL,
    avatar_url    TEXT,
    auth_provider VARCHAR(32)  NOT NULL DEFAULT 'google'
                  CONSTRAINT users_auth_provider_check CHECK (auth_provider IN ('google', 'local')),
    google_sub    VARCHAR(255) UNIQUE,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    deleted_at    TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_users_deleted_at ON users (deleted_at);
