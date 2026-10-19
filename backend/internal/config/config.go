package config

import (
	"bufio"
	"os"
	"strconv"
	"strings"
)

type CuisineMode string

const (
	CuisineModeHardcoded CuisineMode = "hardcoded"
	CuisineModeDatabase  CuisineMode = "database"
	CuisineModeDisabled  CuisineMode = "disabled"
)

type FeatureFlags struct {
	EnableRankedListView   bool        `json:"enable_ranked_list_view"`
	EnableVetoAction       bool        `json:"enable_veto_action"`
	EnableDietarySettings  bool        `json:"enable_dietary_settings"`
	EnableLocalHistory     bool        `json:"enable_local_history"`
	CuisineMode            CuisineMode `json:"cuisine_mode"`
	GooglePlacesConfigured bool        `json:"google_places_configured"`
}

type Config struct {
	Host                string
	Port                string
	DatabaseURL         string
	AdminAPIKey         string
	GooglePlacesAPIKey  string
	RateLimitRPM        int
	RateLimitBurst      int
	MaxRequestBodyBytes int64
	HenryAccessPassphrase string
	HenrySessionSecret    string
	WebDistDir          string
	FeatureFlags        FeatureFlags
}

func loadDotEnv() {
	paths := []string{".env", "../.env"}
	for _, p := range paths {
		f, err := os.Open(p)
		if err != nil {
			continue
		}
		defer f.Close()
		scanner := bufio.NewScanner(f)
		for scanner.Scan() {
			line := strings.TrimSpace(scanner.Text())
			if line == "" || strings.HasPrefix(line, "#") {
				continue
			}
			parts := strings.SplitN(line, "=", 2)
			if len(parts) == 2 {
				key := strings.TrimSpace(parts[0])
				val := strings.TrimSpace(parts[1])
				val = strings.Trim(val, "\"'")
				if os.Getenv(key) == "" {
					_ = os.Setenv(key, val)
				}
			}
		}
		break
	}
}

func LoadConfig() Config {
	loadDotEnv()

	host := os.Getenv("HOST")
	if host == "" {
		host = "127.0.0.1"
	}

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgresql://crawl:crawl_password@localhost:5433/crawl_menu"
	}

	adminKey := os.Getenv("ADMIN_API_KEY")

	rpm := 60
	if val := os.Getenv("RATE_LIMIT_RPM"); val != "" {
		if parsed, err := strconv.Atoi(val); err == nil && parsed >= 0 {
			rpm = parsed
		}
	}

	burst := 20
	if val := os.Getenv("RATE_LIMIT_BURST"); val != "" {
		if parsed, err := strconv.Atoi(val); err == nil && parsed >= 0 {
			burst = parsed
		}
	}

	cuisineMode := CuisineModeDatabase
	if mode := os.Getenv("CUISINE_MODE"); mode != "" {
		switch CuisineMode(mode) {
		case CuisineModeHardcoded, CuisineModeDatabase, CuisineModeDisabled:
			cuisineMode = CuisineMode(mode)
		default:
			cuisineMode = CuisineModeDatabase
		}
	}

	googleKey := os.Getenv("GOOGLE_PLACES_API_KEY")
	if googleKey == "" {
		googleKey = os.Getenv("GOOGLE_MAPS_API_KEY")
	}

	passphrase := os.Getenv("HENRY_ACCESS_PASSPHRASE")
	sessionSecret := os.Getenv("HENRY_SESSION_SECRET")
	webDistDir := os.Getenv("WEB_DIST_DIR")
	if webDistDir != "" {
		if stat, err := os.Stat(webDistDir); err != nil || !stat.IsDir() {
			webDistDir = ""
		}
	}
	if webDistDir == "" {
		for _, candidate := range []string{"/app/web", "app/build/web", "../app/build/web", "./web"} {
			if stat, err := os.Stat(candidate); err == nil && stat.IsDir() {
				webDistDir = candidate
				break
			}
		}
	}

	return Config{
		Host:                  host,
		Port:                  port,
		DatabaseURL:           dbURL,
		AdminAPIKey:           adminKey,
		GooglePlacesAPIKey:    googleKey,
		RateLimitRPM:          rpm,
		RateLimitBurst:        burst,
		MaxRequestBodyBytes:   1 << 20, // 1 MB
		HenryAccessPassphrase: passphrase,
		HenrySessionSecret:    sessionSecret,
		WebDistDir:            webDistDir,
		FeatureFlags: FeatureFlags{
			EnableRankedListView:   true,
			EnableVetoAction:       true,
			EnableDietarySettings:  true,
			EnableLocalHistory:     true,
			CuisineMode:            cuisineMode,
			GooglePlacesConfigured: googleKey != "",
		},
	}
}

