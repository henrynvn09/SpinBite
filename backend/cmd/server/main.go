package main

import (
	"context"
	"log"
	"net/http"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/api"
	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/jackc/pgx/v5/pgxpool"
)

func main() {
	cfg := config.LoadConfig()

	log.Printf("Connecting to PostgreSQL at %s...", cfg.DatabaseURL)
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	pool, err := pgxpool.New(ctx, cfg.DatabaseURL)
	if err != nil {
		log.Fatalf("Failed to initialize connection pool: %v", err)
	}
	defer pool.Close()

	if err := pool.Ping(ctx); err != nil {
		log.Printf("Warning: Database ping failed: %v", err)
	} else {
		log.Printf("Successfully connected to live crawl_menu database!")
	}

	repo := db.NewPostgresRepository(pool)
	server := api.NewServer(cfg, repo)

	addr := ":" + cfg.Port
	log.Printf("Starting SpinBite API server on %s...", addr)
	if err := http.ListenAndServe(addr, server.Router()); err != nil {
		log.Fatalf("Server exited with error: %v", err)
	}
}
