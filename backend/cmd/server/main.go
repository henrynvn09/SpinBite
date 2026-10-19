package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/api"
	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/jackc/pgx/v5/pgxpool"
)

func main() {
	cfg := config.LoadConfig()

	log.Printf("Connecting to PostgreSQL at %s...", cfg.DatabaseURL)
	pingCtx, pingCancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer pingCancel()

	pool, err := pgxpool.New(context.Background(), cfg.DatabaseURL)
	if err != nil {
		log.Fatalf("Failed to initialize connection pool: %v", err)
	}
	defer pool.Close()

	if err := pool.Ping(pingCtx); err != nil {
		log.Printf("Warning: Database ping failed: %v", err)
	} else {
		log.Printf("Successfully connected to live crawl_menu database!")
	}

	schemaCtx, schemaCancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer schemaCancel()

	repo := db.NewPostgresRepository(pool)
	if err := repo.EnsureSchema(schemaCtx); err != nil {
		log.Printf("Warning: Schema migration check: %v", err)
	} else {
		log.Printf("Verified database schema and indexes.")
	}

	server := api.NewServer(cfg, repo)
	log.Printf("Web client distribution directory: %s", cfg.WebDistDir)

	addr := cfg.Host + ":" + cfg.Port
	httpServer := &http.Server{
		Addr:              addr,
		Handler:           server.Router(),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       15 * time.Second,
		WriteTimeout:      30 * time.Second,
		IdleTimeout:       60 * time.Second,
		MaxHeaderBytes:    1 << 20, // 1 MB
	}

	sigCtx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	go func() {
		log.Printf("Starting SpinBite API server on %s...", addr)
		if err := httpServer.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("Server exited with error: %v", err)
		}
	}()

	<-sigCtx.Done()
	log.Printf("Shutting down SpinBite API server gracefully...")

	shutdownCtx, shutdownCancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer shutdownCancel()

	if err := httpServer.Shutdown(shutdownCtx); err != nil {
		log.Printf("Server forced shutdown: %v", err)
	}
	log.Printf("Server exited cleanly.")
}

