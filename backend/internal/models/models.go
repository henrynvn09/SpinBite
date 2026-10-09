package models

type HealthResponse struct {
	Status   string `json:"status"`
	Database string `json:"database"`
	Version  string `json:"version"`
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
	DietaryFlags   []string `json:"dietary_flags,omitempty"`
	MapURL         string   `json:"map_url"`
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
}
