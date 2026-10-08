package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/henrynvn09/spinbite/backend/internal/models"
)

func TestHealthEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/health", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected status 200, got %d", w.Code)
	}

	var resp models.HealthResponse
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if resp.Status != "ok" || resp.Database != "healthy" {
		t.Fatalf("unexpected health response: %+v", resp)
	}
}

func TestCuisinesFeatureGating(t *testing.T) {
	tests := []struct {
		name         string
		cuisineMode  config.CuisineMode
		dbCuisines   []string
		expectedLen  int
		expectedSrc  string
	}{
		{
			name:        "Hardcoded Mode",
			cuisineMode: config.CuisineModeHardcoded,
			expectedLen: 10,
			expectedSrc: "hardcoded",
		},
		{
			name:        "Disabled Mode",
			cuisineMode: config.CuisineModeDisabled,
			expectedLen: 0,
			expectedSrc: "disabled",
		},
		{
			name:        "Database Mode with rows",
			cuisineMode: config.CuisineModeDatabase,
			dbCuisines:  []string{"Vietnamese", "Japanese"},
			expectedLen: 2,
			expectedSrc: "database",
		},
		{
			name:        "Database Mode empty fallback",
			cuisineMode: config.CuisineModeDatabase,
			dbCuisines:  []string{},
			expectedLen: 10,
			expectedSrc: "hardcoded",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			cfg := config.LoadConfig()
			cfg.FeatureFlags.CuisineMode = tt.cuisineMode

			mockRepo := &db.MockRepository{MockCuisines: tt.dbCuisines}
			server := NewServer(cfg, mockRepo)

			req := httptest.NewRequest("GET", "/api/v1/cuisines", nil)
			w := httptest.NewRecorder()

			server.Router().ServeHTTP(w, req)

			if w.Code != http.StatusOK {
				t.Fatalf("expected 200, got %d", w.Code)
			}

			var resp models.CuisineResponse
			if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
				t.Fatalf("failed to parse: %v", err)
			}

			if len(resp.Cuisines) != tt.expectedLen {
				t.Errorf("expected %d cuisines, got %d", tt.expectedLen, len(resp.Cuisines))
			}
			if resp.Source != tt.expectedSrc {
				t.Errorf("expected source %s, got %s", tt.expectedSrc, resp.Source)
			}
		})
	}
}

func TestWheelCandidatesEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockWheelCandidates: []models.WheelCandidate{
			{ID: "1", Title: "Pho Saigon", Mode: "restaurant", Rating: 4.8},
		},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/wheel/candidates?mode=restaurant", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(w.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to decode candidates: %v", err)
	}

	if len(candidates) != 1 || candidates[0].Title != "Pho Saigon" {
		t.Fatalf("unexpected candidates: %+v", candidates)
	}
}
