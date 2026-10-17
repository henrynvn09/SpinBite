package api

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/henrynvn09/spinbite/backend/internal/models"
)

type mockGoogleClient struct {
	candidates []models.WheelCandidate
	err        error
}

func (m *mockGoogleClient) SearchNearbyRestaurants(ctx context.Context, lat, lng, radius float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, error) {
	if m.err != nil {
		return nil, m.err
	}
	var filtered []models.WheelCandidate
	for _, c := range m.candidates {
		if c.Rating >= minRating && c.ReviewCount >= minReviews {
			filtered = append(filtered, c)
		}
	}
	return filtered, nil
}

func TestGooglePlacesProviderDirect(t *testing.T) {
	p := 25.0
	mockPlaces := []models.WheelCandidate{
		{
			ID:          "gp_1",
			Title:       "Google Restaurant High",
			Subtitle:    "123 Google Way",
			Mode:        "restaurant",
			Rating:      4.8,
			ReviewCount: 200,
			Price:       &p,
		},
		{
			ID:          "gp_2",
			Title:       "Google Restaurant Low",
			Subtitle:    "456 Google Way",
			Mode:        "restaurant",
			Rating:      3.9,
			ReviewCount: 15,
			Price:       &p,
		},
	}

	repo := &db.MockRepository{}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	server.SetGoogleClient(&mockGoogleClient{candidates: mockPlaces})

	// Query with provider=google and min_rating=4.0
	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?provider=google&min_rating=4.0&min_reviews=50", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}

	if source := rec.Header().Get("X-Data-Source"); source != "google" {
		t.Fatalf("expected X-Data-Source: google, got %s", source)
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if len(results) != 1 {
		t.Fatalf("expected 1 candidate meeting threshold, got %d", len(results))
	}
	if results[0].Title != "Google Restaurant High" {
		t.Fatalf("expected Google Restaurant High, got %s", results[0].Title)
	}
}

func TestAutoFallbackToGoogleWhenNoDatabaseVenuesWithin40Miles(t *testing.T) {
	p := 20.0
	mockPlaces := []models.WheelCandidate{
		{
			ID:          "gp_fallback",
			Title:       "Remote Oasis Diner",
			Subtitle:    "999 Desert Highway",
			Mode:        "restaurant",
			Rating:      4.9,
			ReviewCount: 500,
			Price:       &p,
		},
	}

	// mockRepository returns 0 restaurants
	repo := &db.MockRepository{
		MockWheelCandidates: []models.WheelCandidate{},
		MockRestaurants:    []models.Restaurant{},
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	server.SetGoogleClient(&mockGoogleClient{candidates: mockPlaces})

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?mode=restaurant&lat=45.0&lng=-115.0", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}

	if rec.Header().Get("X-Data-Source") != "google" {
		t.Fatalf("expected X-Data-Source: google on fallback, got %s", rec.Header().Get("X-Data-Source"))
	}
	if rec.Header().Get("X-Is-Fallback") != "true" {
		t.Fatalf("expected X-Is-Fallback: true, got %s", rec.Header().Get("X-Is-Fallback"))
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if len(results) != 1 || results[0].ID != "gp_fallback" {
		t.Fatalf("expected fallback candidate gp_fallback, got %+v", results)
	}
}

func TestGooglePlacesCacheHit(t *testing.T) {
	p := 15.0
	cachedPlaces := []models.WheelCandidate{
		{
			ID:          "gp_cached_1",
			Title:       "Cached Bistro",
			Subtitle:    "101 Memory Lane",
			Mode:        "restaurant",
			Rating:      4.7,
			ReviewCount: 150,
			Price:       &p,
		},
	}

	repo := &db.MockRepository{
		MockCachedPlaces: cachedPlaces,
		MockIsCovered:    true,
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	// mockGoogleClient will error if called, verifying Google API is skipped
	server.SetGoogleClient(&mockGoogleClient{err: http.ErrHandlerTimeout})

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?provider=google&lat=30.26&lng=-97.74&radius=5000", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}
	if rec.Header().Get("X-Data-Source") != "google" {
		t.Fatalf("expected X-Data-Source: google, got %s", rec.Header().Get("X-Data-Source"))
	}
	if rec.Header().Get("X-Cache") != "HIT" {
		t.Fatalf("expected X-Cache: HIT, got %s", rec.Header().Get("X-Cache"))
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(results) != 1 || results[0].ID != "gp_cached_1" {
		t.Fatalf("expected gp_cached_1, got %+v", results)
	}
}

func TestGooglePlacesCacheEmptyCoveredFallsThroughToGoogle(t *testing.T) {
	p := 25.0
	freshPlaces := []models.WheelCandidate{
		{
			ID:          "gp_fallback_1",
			Title:       "Fallback Diner",
			Subtitle:    "202 Elm St",
			Mode:        "restaurant",
			Rating:      4.5,
			ReviewCount: 90,
			Price:       &p,
		},
	}

	// Mock where isCovered is true, but cached places is empty (the bug we diagnosed!)
	repo := &db.MockRepository{
		MockCachedPlaces: []models.WheelCandidate{},
		MockIsCovered:    true,
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	server.SetGoogleClient(&mockGoogleClient{candidates: freshPlaces})

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?provider=google&lat=32.77&lng=-96.79&radius=5000", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}
	// Must NOT be HIT with 0 candidates; must fall through to Google Places / fallback and return candidates
	if rec.Header().Get("X-Cache") == "HIT" {
		t.Fatalf("expected cache MISS when cache is empty, got HIT")
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(results) != 1 || results[0].ID != "gp_fallback_1" {
		t.Fatalf("expected fresh candidates from Google client, got %+v", results)
	}
}

func TestGooglePlacesCacheMissAndSave(t *testing.T) {
	p := 30.0
	freshPlaces := []models.WheelCandidate{
		{
			ID:          "gp_fresh_1",
			Title:       "Freshly Scanned Grill",
			Subtitle:    "777 New Road",
			Mode:        "restaurant",
			Rating:      4.6,
			ReviewCount: 88,
			Price:       &p,
		},
	}

	repo := &db.MockRepository{
		MockCachedPlaces: nil,
		MockIsCovered:    false,
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	server.SetGoogleClient(&mockGoogleClient{candidates: freshPlaces})

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?provider=google&lat=30.26&lng=-97.74&radius=5000", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}
	if rec.Header().Get("X-Data-Source") != "google" {
		t.Fatalf("expected X-Data-Source: google, got %s", rec.Header().Get("X-Data-Source"))
	}
	if rec.Header().Get("X-Cache") != "MISS" {
		t.Fatalf("expected X-Cache: MISS, got %s", rec.Header().Get("X-Cache"))
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(results) != 1 || results[0].ID != "gp_fresh_1" {
		t.Fatalf("expected gp_fresh_1, got %+v", results)
	}

	// Verify async persistence ran
	importTime := func() {
		// give background goroutine up to 200ms to persist
		for i := 0; i < 20; i++ {
			if len(repo.SavedScans) > 0 {
				break
			}
			<-time.After(10 * time.Millisecond)
		}
	}
	importTime()

	if len(repo.SavedScans) != 1 {
		t.Fatalf("expected 1 scan saved to database, got %d", len(repo.SavedScans))
	}
	if len(repo.SavedScans[0].Candidates) != 1 || repo.SavedScans[0].Candidates[0].ID != "gp_fresh_1" {
		t.Fatalf("expected saved candidate gp_fresh_1, got %+v", repo.SavedScans[0].Candidates)
	}
}

func TestAutoFallbackToGoogleWithCacheHit(t *testing.T) {
	p := 25.0
	cachedPlaces := []models.WheelCandidate{
		{
			ID:          "gp_remote_cached",
			Title:       "Remote Cached Diner",
			Subtitle:    "999 Desert Highway",
			Mode:        "restaurant",
			Rating:      4.9,
			ReviewCount: 500,
			Price:       &p,
		},
	}

	repo := &db.MockRepository{
		MockWheelCandidates: []models.WheelCandidate{},
		MockRestaurants:    []models.Restaurant{},
		MockCachedPlaces:   cachedPlaces,
		MockIsCovered:      true,
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	// Google client errors if called, ensuring cache is used
	server.SetGoogleClient(&mockGoogleClient{err: http.ErrHandlerTimeout})

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?mode=restaurant&lat=45.0&lng=-115.0", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", rec.Code)
	}
	if rec.Header().Get("X-Data-Source") != "google" {
		t.Fatalf("expected X-Data-Source: google, got %s", rec.Header().Get("X-Data-Source"))
	}
	if rec.Header().Get("X-Is-Fallback") != "true" {
		t.Fatalf("expected X-Is-Fallback: true, got %s", rec.Header().Get("X-Is-Fallback"))
	}
	if rec.Header().Get("X-Cache") != "HIT" {
		t.Fatalf("expected X-Cache: HIT, got %s", rec.Header().Get("X-Cache"))
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(results) != 1 || results[0].ID != "gp_remote_cached" {
		t.Fatalf("expected fallback candidate gp_remote_cached, got %+v", results)
	}
}

func TestHTTPGooglePlacesClient_MissingAPIKey(t *testing.T) {
	client := NewGooglePlacesClient("")
	_, err := client.SearchNearbyRestaurants(context.Background(), 30.26, -97.74, 5000, 4.0, 10, 10)
	if err == nil {
		t.Fatal("expected error when API key is missing, got nil")
	}
	expected := "google places api key is not configured in environment"
	if err.Error() != expected {
		t.Fatalf("expected error message %q, got %q", expected, err.Error())
	}
}

type mockRoundTripper func(req *http.Request) (*http.Response, error)

func (m mockRoundTripper) RoundTrip(req *http.Request) (*http.Response, error) {
	return m(req)
}

func TestHTTPGooglePlacesClient_Pagination(t *testing.T) {
	page1Body := `{
		"status": "OK",
		"next_page_token": "token_123",
		"results": [
			{
				"place_id": "place_1",
				"name": "Restaurant One",
				"vicinity": "100 Street A",
				"rating": 4.5,
				"user_ratings_total": 50,
				"price_level": 2,
				"geometry": {"location": {"lat": 30.26, "lng": -97.74}}
			}
		]
	}`

	page2Body := `{
		"status": "OK",
		"results": [
			{
				"place_id": "place_2",
				"name": "Restaurant Two",
				"vicinity": "200 Street B",
				"rating": 4.8,
				"user_ratings_total": 120,
				"price_level": 3,
				"geometry": {"location": {"lat": 30.27, "lng": -97.75}}
			}
		]
	}`

	callCount := 0
	client := &HTTPGooglePlacesClient{
		APIKey: "test_key",
		HTTPClient: &http.Client{
			Transport: mockRoundTripper(func(req *http.Request) (*http.Response, error) {
				callCount++
				pageToken := req.URL.Query().Get("pagetoken")
				var body string
				if pageToken == "" {
					body = page1Body
				} else if pageToken == "token_123" {
					body = page2Body
				}

				rec := httptest.NewRecorder()
				rec.Header().Set("Content-Type", "application/json")
				rec.WriteHeader(http.StatusOK)
				_, _ = rec.WriteString(body)
				return rec.Result(), nil
			}),
		},
	}

	results, err := client.SearchNearbyRestaurants(context.Background(), 30.26, -97.74, 5000, 4.0, 10, 10)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if len(results) != 2 {
		t.Fatalf("expected 2 candidates across 2 pages, got %d", len(results))
	}
	if results[0].ID != "gp_place_1" || results[1].ID != "gp_place_2" {
		t.Fatalf("unexpected candidates: %+v", results)
	}
	if callCount != 2 {
		t.Fatalf("expected 2 HTTP requests, got %d", callCount)
	}
}

func TestGooglePlacesProviderFallbackWhenUnconfigured(t *testing.T) {
	dbCandidates := []models.WheelCandidate{
		{
			ID:       "db_rest_1",
			Title:    "Local DB Taqueria",
			Subtitle: "123 Main St",
			Mode:     "restaurant",
			Rating:   4.8,
		},
	}

	repo := &db.MockRepository{
		MockWheelCandidates: dbCandidates,
		MockCachedPlaces:   nil,
		MockIsCovered:      false,
	}
	cfg := config.Config{}
	server := NewServer(cfg, repo)
	// Empty API key client will error with "google places api key is not configured in environment"
	server.SetGoogleClient(NewGooglePlacesClient(""))

	req := httptest.NewRequest(http.MethodGet, "/api/v1/wheel/candidates?provider=google&lat=32.77&lng=-96.79&radius=5000", nil)
	rec := httptest.NewRecorder()

	server.Router().ServeHTTP(rec, req)

	if rec.Code != http.StatusOK {
		t.Fatalf("expected status 200 via database fallback, got %d", rec.Code)
	}
	if rec.Header().Get("X-Data-Source") != "database-fallback" {
		t.Fatalf("expected X-Data-Source: database-fallback, got %s", rec.Header().Get("X-Data-Source"))
	}
	if rec.Header().Get("X-Fallback-Reason") != "google places api key is not configured in environment" {
		t.Fatalf("expected X-Fallback-Reason header, got %s", rec.Header().Get("X-Fallback-Reason"))
	}

	var results []models.WheelCandidate
	if err := json.NewDecoder(rec.Body).Decode(&results); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if len(results) != 1 || results[0].ID != "db_rest_1" {
		t.Fatalf("expected fallback candidate db_rest_1, got %+v", results)
	}
}



