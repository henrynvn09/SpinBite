package config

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
	return Config{
		Port:        "8080",
		DatabaseURL: "postgresql://crawl:crawl_password@localhost:5433/crawl_menu",
		FeatureFlags: FeatureFlags{
			EnableRankedListView:  true,
			EnableVetoAction:      true,
			EnableDietarySettings: true,
			EnableLocalHistory:    true,
			CuisineMode:           CuisineModeDatabase, // live database now fully populated with 10 cuisines!
		},
	}
}
