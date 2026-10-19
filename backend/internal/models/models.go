package models

// SpinMode represents the target entity for a wheel spin per CONTEXT.md
type SpinMode string

const (
	SpinModeCuisine    SpinMode = "cuisine"
	SpinModeDish       SpinMode = "dish"
	SpinModeRestaurant SpinMode = "restaurant"
)

// DietaryFlag represents dietary restrictions applied to dishes/restaurants
type DietaryFlag string

const (
	DietaryHalal      DietaryFlag = "HALAL"
	DietaryVegan      DietaryFlag = "VEGAN"
	DietaryVegetarian DietaryFlag = "VEGETARIAN"
	DietaryGlutenFree DietaryFlag = "GLUTEN_FREE"
)

// Default geo location and query boundaries (Dallas-Fort Worth metropolitan area)
const (
	DefaultLatitude       = 32.7767
	DefaultLongitude      = -96.7970
	DefaultRadiusMeters   = 15000.0
	DefaultCandidateCount = 8
	DefaultResultLimit    = 20
)

type HealthResponse struct {
	Status   string `json:"status"`
	Database string `json:"database"`
	Version  string `json:"version"`
}

type ErrorResponse struct {
	Error string `json:"error"`
}

type CuisineResponse struct {
	Cuisines []string `json:"cuisines"`
	Source   string   `json:"source"`
}

type Restaurant struct {
	ID           string   `json:"id"`
	Name         string   `json:"name"`
	Address      string   `json:"address"`
	GooglePlaceID string  `json:"google_place_id"`
	Cuisine      *string  `json:"cuisine,omitempty"`
	Rating       float64  `json:"rating"`
	ReviewCount  int      `json:"review_count"`
	PriceLevel   int      `json:"price_level"`
	Latitude     float64  `json:"latitude"`
	Longitude    float64  `json:"longitude"`
	DistanceMeters *float64 `json:"distance_meters,omitempty"`
	MapURL       string   `json:"map_url"`
}

type Dish struct {
	ID             string   `json:"id"`
	Name           string   `json:"name"`
	CanonicalDish  *string  `json:"canonical_dish,omitempty"`
	Description    *string  `json:"description,omitempty"`
	BasePrice      *float64 `json:"base_price,omitempty"`
	RestaurantID   string   `json:"restaurant_id"`
	RestaurantName string   `json:"restaurant_name"`
	Rating         float64  `json:"rating"`
	GooglePlaceID  string   `json:"google_place_id"`
	DietaryFlags      []string `json:"dietary_flags,omitempty"`
	MapURL            string   `json:"map_url"`
	RestaurantAddress string   `json:"restaurant_address,omitempty"`
	Latitude          *float64 `json:"latitude,omitempty"`
	Longitude         *float64 `json:"longitude,omitempty"`
}

type WheelCandidate struct {
	ID          string   `json:"id"`
	Title       string   `json:"title"`
	Subtitle    string   `json:"subtitle"`
	Mode        string   `json:"mode"` // cuisine, dish, restaurant
	Rating      float64  `json:"rating"`
	ReviewCount int      `json:"review_count"`
	Price       *float64 `json:"price,omitempty"`
	MapURL      string   `json:"map_url,omitempty"`
	Latitude    *float64 `json:"latitude,omitempty"`
	Longitude   *float64 `json:"longitude,omitempty"`
}

type LogEntry struct {
	Timestamp  string `json:"timestamp"`
	Level      string `json:"level"`
	Tag        string `json:"tag"`
	Message    string `json:"message"`
	Error      string `json:"error,omitempty"`
	StackTrace string `json:"stack_trace,omitempty"`
}

type TelemetryReport struct {
	ID           string     `json:"id"`
	DeviceID     string     `json:"device_id,omitempty"`
	AppVersion   string     `json:"app_version,omitempty"`
	UserFeedback string     `json:"user_feedback,omitempty"`
	Timestamp    string     `json:"timestamp"`
	LogCount     int        `json:"log_count"`
	Logs         []LogEntry `json:"logs"`
	ReceivedAt   string     `json:"received_at"`
}

type TelemetryResponse struct {
	Status        string `json:"status"`
	ReportID      string `json:"report_id"`
	EntriesStored int    `json:"entries_stored"`
	ReceivedAt    string `json:"received_at"`
}

type TelemetryListResponse struct {
	Total   int               `json:"total"`
	Reports []TelemetryReport `json:"reports"`
}

type LocationReverseResponse struct {
	DisplayName string `json:"display_name"`
	City        string `json:"city,omitempty"`
	State       string `json:"state,omitempty"`
}


