// Comando migrate: aplica las migraciones pendientes y termina.
package main

import (
	"fmt"
	"os"

	"github.com/jajm2797/fitcore/backend/internal/infrastructure/persistence/migrator"
)

func main() {
	url := os.Getenv("DATABASE_URL")
	if url == "" {
		fmt.Fprintln(os.Stderr, "DATABASE_URL is required")
		os.Exit(1)
	}
	if err := migrator.Up(url); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	fmt.Println("migrations applied")
}
