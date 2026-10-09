package config

import "os"

type CuisineMode string

const (
	CuisineModeHardcoded CuisineMode = "hardcoded"
	CuisineModeDatabase  CuisineMode = "database"
	CuisineModeDisabled  CuisineMode = "disabled"
)

type FeatureFlags struct {
	EnableRankedListView bool        `json:"enable_ranked_list_view"`
	EnableVetoAction     bool        `json:"enable_veto_action"`
	EnableDietarySettings bool       `json:"enable_dietary_settings"`
	EnableLocalHistory   bool        `json:"enable_local_history"`
	CuisineMode          CuisineMode `json:"cuisine_mode"`
}

type Config struct {
	Port         string
	DatabaseURL  string
	FeatureFlags FeatureFlags
}

func LoadConfig() Config {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		dbURL = "postgresql://crawl:crawl_password@localhost:5433/crawl_menu"
	}

	cuisineMode := CuisineModeDatabase
	if mode := os.Getenv("CUISINE_MODE"); mode != "" {
		cuisineMode = CuisineMode(mode)
	}

	return Config{
		Port:        port,
		DatabaseURL: dbURL,
		FeatureFlags: FeatureFlags{
			EnableRankedListView:  true,
			EnableVetoAction:      true,
			EnableDietarySettings: true,
			EnableLocalHistory:    true,
			CuisineMode:           cuisineMode,
		},
	}
}
