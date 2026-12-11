// Package migrations embebe los archivos SQL versionados.
package migrations

import "embed"

//go:embed *.sql
var FS embed.FS
