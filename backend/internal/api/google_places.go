package api

import (
	"context"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/models"
)

type GooglePlacesClient interface {
	SearchNearbyRestaurants(ctx context.Context, lat, lng, radius float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, error)
}

type HTTPGooglePlacesClient struct {
	APIKey     string
	HTTPClient *http.Client
}

func NewGooglePlacesClient(apiKey string) *HTTPGooglePlacesClient {
	return &HTTPGooglePlacesClient{
		APIKey: apiKey,
		HTTPClient: &http.Client{
			Timeout: 10 * time.Second,
		},
	}
}

type googlePlacesNearbyResponse struct {
	Results []struct {
		PlaceID          string   `json:"place_id"`
		Name             string   `json:"name"`
		Rating           float64  `json:"rating"`
		UserRatingsTotal int      `json:"user_ratings_total"`
		Vicinity         string   `json:"vicinity"`
		PriceLevel       int      `json:"price_level"`
		Types            []string `json:"types"`
		Geometry         struct {
			Location struct {
				Lat float64 `json:"lat"`
				Lng float64 `json:"lng"`
			} `json:"location"`
		} `json:"geometry"`
	} `json:"results"`
	Status        string `json:"status"`
	ErrorMessage  string `json:"error_message"`
	NextPageToken string `json:"next_page_token"`
}

func (c *HTTPGooglePlacesClient) SearchNearbyRestaurants(ctx context.Context, lat, lng, radius float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, error) {
	if c.APIKey == "" {
		return nil, fmt.Errorf("google places api key is not configured in environment")
	}

	targetCount := count
	if targetCount <= 0 || targetCount > 100 {
		targetCount = 100
	}

	var candidates []models.WheelCandidate
	seenPlaceIDs := make(map[string]bool)
	var nextPageToken string

	for page := 1; page <= 3; page++ {
		var endpoint string
		if page == 1 {
			endpoint = fmt.Sprintf("https://maps.googleapis.com/maps/api/place/nearbysearch/json?location=%f,%f&radius=%.0f&type=restaurant&key=%s",
				lat, lng, radius, url.QueryEscape(c.APIKey))
		} else {
			if nextPageToken == "" {
				break
			}
			// Google Places API requires ~2 seconds delay before nextPageToken becomes active
			select {
			case <-ctx.Done():
				return nil, ctx.Err()
			case <-time.After(2 * time.Second):
			}
			endpoint = fmt.Sprintf("https://maps.googleapis.com/maps/api/place/nearbysearch/json?pagetoken=%s&key=%s",
				url.QueryEscape(nextPageToken), url.QueryEscape(c.APIKey))
		}

		req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
		if err != nil {
			return nil, err
		}

		resp, err := c.HTTPClient.Do(req)
		if err != nil {
			return nil, fmt.Errorf("google places request failed: %w", err)
		}

		if resp.StatusCode != http.StatusOK {
			resp.Body.Close()
			return nil, fmt.Errorf("google places returned status %d", resp.StatusCode)
		}

		var data googlePlacesNearbyResponse
		err = json.NewDecoder(resp.Body).Decode(&data)
		resp.Body.Close()
		if err != nil {
			return nil, fmt.Errorf("decoding google places response failed: %w", err)
		}

		// Handle possible INVALID_REQUEST retry once if nextPageToken was not ready yet
		if page > 1 && data.Status == "INVALID_REQUEST" {
			select {
			case <-ctx.Done():
				return nil, ctx.Err()
			case <-time.After(1500 * time.Millisecond):
			}
			retryReq, rErr := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
			if rErr == nil {
				if retryResp, rRespErr := c.HTTPClient.Do(retryReq); rRespErr == nil {
					if retryResp.StatusCode == http.StatusOK {
						var retryData googlePlacesNearbyResponse
						if json.NewDecoder(retryResp.Body).Decode(&retryData) == nil {
							data = retryData
						}
					}
					retryResp.Body.Close()
				}
			}
		}

		if data.Status != "OK" && data.Status != "ZERO_RESULTS" {
			return nil, fmt.Errorf("google places error: %s - %s", data.Status, data.ErrorMessage)
		}

		for _, p := range data.Results {
			if seenPlaceIDs[p.PlaceID] {
				continue
			}
			seenPlaceIDs[p.PlaceID] = true

			if p.Rating < minRating || p.UserRatingsTotal < minReviews {
				continue
			}

			price := float64(p.PriceLevel * 15)
			if price <= 0 {
				price = 15.0
			}

			latVal := p.Geometry.Location.Lat
			lngVal := p.Geometry.Location.Lng
			if latVal == 0 && lngVal == 0 {
				latVal = lat
				lngVal = lng
			}

			queryText := p.Name
			if p.Vicinity != "" && !strings.Contains(strings.ToLower(p.Vicinity), strings.ToLower(p.Name)) {
				queryText = fmt.Sprintf("%s, %s", p.Name, p.Vicinity)
			} else if p.Vicinity != "" {
				queryText = p.Vicinity
			}
			var mapURL string
			if strings.HasPrefix(p.PlaceID, "ChIJ") {
				mapURL = fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s&query_place_id=%s", url.QueryEscape(p.Name), url.QueryEscape(p.PlaceID))
			} else {
				mapURL = fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s", url.QueryEscape(queryText))
			}

			roundLat := math.Round(latVal*100000) / 100000
			roundLng := math.Round(lngVal*100000) / 100000

			candidates = append(candidates, models.WheelCandidate{
				ID:          "gp_" + p.PlaceID,
				Title:       p.Name,
				Subtitle:    p.Vicinity,
				Mode:        string(models.SpinModeRestaurant),
				Rating:      p.Rating,
				ReviewCount: p.UserRatingsTotal,
				Price:       &price,
				MapURL:      mapURL,
				Latitude:    &roundLat,
				Longitude:   &roundLng,
			})
		}

		nextPageToken = data.NextPageToken
		if nextPageToken == "" || len(candidates) >= targetCount {
			break
		}
	}

	if count > 0 && len(candidates) > count {
		return candidates[:count], nil
	}

	return candidates, nil
}

