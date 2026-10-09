//go:build e2e

package e2e


import (
	"encoding/json"
	"net/http"
	"os"
	"testing"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/models"
)

func getBaseURL() string {
	url := os.Getenv("SPINBITE_E2E_URL")
	if url == "" {
		url = "http://localhost:8080"
	}
	return url
}

func TestLiveHealthEndpoint(t *testing.T) {
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(getBaseURL() + "/health")
	if err != nil {
		t.Fatalf("failed to connect to live backend: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}

	var health models.HealthResponse
	if err := json.NewDecoder(resp.Body).Decode(&health); err != nil {
		t.Fatalf("failed to parse health response: %v", err)
	}

	if health.Status != "ok" {
		t.Errorf("expected status 'ok', got '%s'", health.Status)
	}
	if health.Database != "healthy" {
		t.Errorf("expected database 'healthy', got '%s'", health.Database)
	}
}

func TestLiveCuisinesEndpoint(t *testing.T) {
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(getBaseURL() + "/api/v1/cuisines")
	if err != nil {
		t.Fatalf("failed to call live cuisines endpoint: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}

	var data models.CuisineResponse
	if err := json.NewDecoder(resp.Body).Decode(&data); err != nil {
		t.Fatalf("failed to parse cuisines json: %v", err)
	}

	if len(data.Cuisines) == 0 {
		t.Fatalf("expected non-empty cuisines list from live database")
	}

	if data.Source != "database" {
		t.Errorf("expected source to be 'database', got '%s'", data.Source)
	}

	t.Logf("Live database returned %d cuisines: %v", len(data.Cuisines), data.Cuisines)
}

func TestLiveWheelCandidatesModeCuisine(t *testing.T) {
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(getBaseURL() + "/api/v1/wheel/candidates?mode=cuisine&count=8")
	if err != nil {
		t.Fatalf("failed to call wheel candidates: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(resp.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to parse candidates: %v", err)
	}

	if len(candidates) != 8 {
		t.Errorf("expected 8 cuisine candidates, got %d", len(candidates))
	}

	for _, c := range candidates {
		if c.Mode != "cuisine" || c.Title == "" {
			t.Errorf("invalid cuisine candidate: %+v", c)
		}
	}
}

func TestLiveWheelCandidatesModeRestaurant(t *testing.T) {
	client := &http.Client{Timeout: 5 * time.Second}
	// Coordinates centered around Dallas-Fort Worth where data is crawled
	resp, err := client.Get(getBaseURL() + "/api/v1/wheel/candidates?mode=restaurant&lat=32.7767&lng=-96.7970&radius=25000&count=8")
	if err != nil {
		t.Fatalf("failed to call restaurant candidates: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(resp.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to parse candidates: %v", err)
	}

	if len(candidates) == 0 {
		t.Fatalf("expected live restaurant candidates within DFW radius, got 0")
	}

	first := candidates[0]
	if first.Title == "" || first.MapURL == "" {
		t.Errorf("restaurant candidate missing title or mapURL: %+v", first)
	}
	t.Logf("Top candidate from live DB: %s (★ %.1f) - Map URL: %s", first.Title, first.Rating, first.MapURL)
}

func TestLiveRestaurantsEndpointWithCuisineFilter(t *testing.T) {
	client := &http.Client{Timeout: 5 * time.Second}
	resp, err := client.Get(getBaseURL() + "/api/v1/restaurants?cuisine=Mexican&lat=32.7767&lng=-96.7970&radius=25000&limit=5")
	if err != nil {
		t.Fatalf("failed to call restaurants with cuisine filter: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}

	var restaurants []models.Restaurant
	if err := json.NewDecoder(resp.Body).Decode(&restaurants); err != nil {
		t.Fatalf("failed to parse restaurants: %v", err)
	}

	if len(restaurants) == 0 {
		t.Fatalf("expected Mexican restaurants within radius, got 0")
	}

	for _, r := range restaurants {
		if r.Cuisine == nil || *r.Cuisine != "Mexican" {
			t.Errorf("expected cuisine Mexican, got %v", r.Cuisine)
		}
		if r.Rating <= 0 {
			t.Errorf("expected positive rating, got %f", r.Rating)
		}
	}
	t.Logf("Found %d Mexican restaurants near coordinates. Top: %s", len(restaurants), restaurants[0].Name)
}
