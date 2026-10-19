package config

import (
	"os"
	"testing"
)

func TestLoadConfigDefaults(t *testing.T) {
	_ = os.Unsetenv("PORT")
	_ = os.Unsetenv("DATABASE_URL")
	_ = os.Unsetenv("CUISINE_MODE")

	cfg := LoadConfig()
	if cfg.Port != "8080" {
		t.Errorf("expected default port 8080, got %s", cfg.Port)
	}
	if cfg.FeatureFlags.CuisineMode != CuisineModeDatabase {
		t.Errorf("expected default cuisine mode database, got %s", cfg.FeatureFlags.CuisineMode)
	}
}

func TestLoadConfigCustomCuisineMode(t *testing.T) {
	_ = os.Setenv("CUISINE_MODE", "disabled")
	cfg := LoadConfig()
	if cfg.FeatureFlags.CuisineMode != CuisineModeDisabled {
		t.Errorf("expected cuisine mode disabled, got %s", cfg.FeatureFlags.CuisineMode)
	}

	_ = os.Setenv("CUISINE_MODE", "invalid_mode_value")
	cfgInvalid := LoadConfig()
	if cfgInvalid.FeatureFlags.CuisineMode != CuisineModeDatabase {
		t.Errorf("expected fallback to database, got %s", cfgInvalid.FeatureFlags.CuisineMode)
	}
	_ = os.Unsetenv("CUISINE_MODE")
}

func TestLoadConfigSecurityDefaults(t *testing.T) {
	_ = os.Unsetenv("HOST")
	_ = os.Unsetenv("ADMIN_API_KEY")
	_ = os.Unsetenv("RATE_LIMIT_RPM")
	_ = os.Unsetenv("RATE_LIMIT_BURST")

	cfg := LoadConfig()
	if cfg.Host != "127.0.0.1" {
		t.Errorf("expected default host 127.0.0.1, got %s", cfg.Host)
	}
	if cfg.AdminAPIKey != "" {
		t.Errorf("expected empty default admin key, got %s", cfg.AdminAPIKey)
	}
	if cfg.RateLimitRPM != 60 {
		t.Errorf("expected default rate limit rpm 60, got %d", cfg.RateLimitRPM)
	}
	if cfg.RateLimitBurst != 20 {
		t.Errorf("expected default rate limit burst 20, got %d", cfg.RateLimitBurst)
	}
	if cfg.MaxRequestBodyBytes != 1<<20 {
		t.Errorf("expected 1MB max body, got %d", cfg.MaxRequestBodyBytes)
	}
}

func TestLoadConfigCustomSecurity(t *testing.T) {
	_ = os.Setenv("HOST", "0.0.0.0")
	_ = os.Setenv("ADMIN_API_KEY", "super-secret-123")
	_ = os.Setenv("RATE_LIMIT_RPM", "120")
	_ = os.Setenv("RATE_LIMIT_BURST", "40")

	cfg := LoadConfig()
	if cfg.Host != "0.0.0.0" {
		t.Errorf("expected host 0.0.0.0, got %s", cfg.Host)
	}
	if cfg.AdminAPIKey != "super-secret-123" {
		t.Errorf("expected admin key super-secret-123, got %s", cfg.AdminAPIKey)
	}
	if cfg.RateLimitRPM != 120 {
		t.Errorf("expected rate limit rpm 120, got %d", cfg.RateLimitRPM)
	}
	if cfg.RateLimitBurst != 40 {
		t.Errorf("expected rate limit burst 40, got %d", cfg.RateLimitBurst)
	}

	_ = os.Unsetenv("HOST")
	_ = os.Unsetenv("ADMIN_API_KEY")
	_ = os.Unsetenv("RATE_LIMIT_RPM")
	_ = os.Unsetenv("RATE_LIMIT_BURST")
}

func TestLoadConfigHenryWeb(t *testing.T) {
	tmpDir := t.TempDir()
	_ = os.Setenv("HENRY_ACCESS_PASSPHRASE", "test-passphrase-256")
	_ = os.Setenv("HENRY_SESSION_SECRET", "test-session-secret")
	_ = os.Setenv("WEB_DIST_DIR", tmpDir)

	cfg := LoadConfig()
	if cfg.HenryAccessPassphrase != "test-passphrase-256" {
		t.Errorf("expected passphrase test-passphrase-256, got %s", cfg.HenryAccessPassphrase)
	}
	if cfg.HenrySessionSecret != "test-session-secret" {
		t.Errorf("expected session secret test-session-secret, got %s", cfg.HenrySessionSecret)
	}
	if cfg.WebDistDir != tmpDir {
		t.Errorf("expected web dist dir %s, got %s", tmpDir, cfg.WebDistDir)
	}

	_ = os.Unsetenv("HENRY_ACCESS_PASSPHRASE")
	_ = os.Unsetenv("HENRY_SESSION_SECRET")
	_ = os.Unsetenv("WEB_DIST_DIR")
}
