package api

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strconv"
	"strings"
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

func TestHealthEndpointDegraded(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		PingError: http.ErrServerClosed,
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/health", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusServiceUnavailable {
		t.Fatalf("expected status 503, got %d", w.Code)
	}

	var resp models.HealthResponse
	if err := json.NewDecoder(w.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if resp.Status != "degraded" {
		t.Fatalf("expected degraded status, got %s", resp.Status)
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

func TestDishWheelCandidates100CountEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockWheelCandidates: make([]models.WheelCandidate, 100),
	}
	for i := 0; i < 100; i++ {
		mockRepo.MockWheelCandidates[i] = models.WheelCandidate{
			ID:    strconv.Itoa(i + 1),
			Title: fmt.Sprintf("Dish %d", i+1),
			Mode:  "dish",
		}
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/wheel/candidates?mode=dish&count=100&cuisine=Mexican", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(w.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to decode candidates: %v", err)
	}

	if len(candidates) != 100 {
		t.Fatalf("expected 100 candidates, got %d", len(candidates))
	}
}

func TestCuisineWheelCandidatesEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/wheel/candidates?mode=cuisine&count=4", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(w.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to decode candidates: %v", err)
	}

	if len(candidates) != 4 {
		t.Fatalf("expected 4 cuisine candidates, got %d", len(candidates))
	}
	if candidates[0].Mode != string(models.SpinModeCuisine) {
		t.Fatalf("expected mode cuisine, got %s", candidates[0].Mode)
	}
}

func TestRestaurantsWithDietaryEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockRestaurants: []models.Restaurant{
			{ID: "1", Name: "Halal Grill", Rating: 4.9},
		},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/restaurants?dietary=HALAL", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var rests []models.Restaurant
	if err := json.NewDecoder(w.Body).Decode(&rests); err != nil {
		t.Fatalf("failed to decode restaurants: %v", err)
	}

	if len(rests) != 1 || rests[0].Name != "Halal Grill" {
		t.Fatalf("unexpected restaurants: %+v", rests)
	}
}

func TestDishesEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockDishes: []models.Dish{
			{ID: "d1", Name: "Beef Pho", Rating: 4.9, RestaurantName: "Pho Saigon"},
		},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/dishes?cuisine=Vietnamese", nil)
	w := httptest.NewRecorder()

	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var dishes []models.Dish
	if err := json.NewDecoder(w.Body).Decode(&dishes); err != nil {
		t.Fatalf("failed to decode dishes: %v", err)
	}

	if len(dishes) != 1 || dishes[0].Name != "Beef Pho" {
		t.Fatalf("unexpected dishes: %+v", dishes)
	}
}

func TestGeoParamsClamping(t *testing.T) {
	q := url.Values{}
	q.Set("lat", "120.0") // Out of range > 90
	q.Set("lng", "-200.0") // Out of range < -180
	q.Set("radius", "50") // Under 100

	lat, lng, radius := parseGeoParams(q)
	if lat != models.DefaultLatitude {
		t.Errorf("expected default lat %f, got %f", models.DefaultLatitude, lat)
	}
	if lng != models.DefaultLongitude {
		t.Errorf("expected default lng %f, got %f", models.DefaultLongitude, lng)
	}
	if radius != 100 {
		t.Errorf("expected clamped radius 100, got %f", radius)
	}

	qMax := url.Values{}
	qMax.Set("radius", "100000") // Over 40 miles (64374 meters)
	_, _, maxRadius := parseGeoParams(qMax)
	if maxRadius != 64374 {
		t.Errorf("expected max clamped radius 64374, got %f", maxRadius)
	}
}

func TestQueryLimitAndCountClamping(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockRestaurants: []models.Restaurant{
			{ID: "1", Name: "Test Rest"},
		},
	}
	server := NewServer(cfg, mockRepo)

	// Negative limit clamped to 1
	req := httptest.NewRequest("GET", "/api/v1/restaurants?limit=-5", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	// Excess count clamped to 24
	req2 := httptest.NewRequest("GET", "/api/v1/wheel/candidates?count=999", nil)
	w2 := httptest.NewRecorder()
	server.Router().ServeHTTP(w2, req2)
	if w2.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w2.Code)
	}
}

func TestParseList(t *testing.T) {
	empty := parseList("")
	if empty != nil {
		t.Errorf("expected nil for empty string, got %v", empty)
	}

	items := parseList(" HALAL , VEGAN ,  ")
	if len(items) != 2 || items[0] != "HALAL" || items[1] != "VEGAN" {
		t.Errorf("expected trimmed items [HALAL VEGAN], got %v", items)
	}
}

func TestConfigEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/config", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var flags config.FeatureFlags
	if err := json.NewDecoder(w.Body).Decode(&flags); err != nil {
		t.Fatalf("failed to decode flags: %v", err)
	}

	if !flags.EnableRankedListView || !flags.EnableVetoAction {
		t.Fatalf("unexpected flags: %+v", flags)
	}
}

func TestRestaurantsWithDishFilterEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockRestaurants: []models.Restaurant{
			{ID: "r1", Name: "Pho Bistro", Rating: 4.8},
		},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/restaurants?dish=Pho", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var rests []models.Restaurant
	if err := json.NewDecoder(w.Body).Decode(&rests); err != nil {
		t.Fatalf("failed to decode restaurants: %v", err)
	}

	if len(rests) != 1 || rests[0].Name != "Pho Bistro" {
		t.Fatalf("unexpected restaurants: %+v", rests)
	}
}

func TestSanitizeQueryParam(t *testing.T) {
	short := sanitizeQueryParam("  hello  ", 10)
	if short != "hello" {
		t.Fatalf("expected hello, got %s", short)
	}

	longInput := strings.Repeat("a", 150)
	truncated := sanitizeQueryParam(longInput, 100)
	if len(truncated) != 100 {
		t.Fatalf("expected length 100, got %d", len(truncated))
	}
}

func TestCuisineModeDisabledFallback(t *testing.T) {
	cfg := config.LoadConfig()
	cfg.FeatureFlags.CuisineMode = config.CuisineModeDisabled
	mockRepo := &db.MockRepository{
		MockWheelCandidates: []models.WheelCandidate{
			{ID: "r1", Title: "Pho Star", Mode: "restaurant"},
		},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/wheel/candidates?mode=cuisine", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var candidates []models.WheelCandidate
	if err := json.NewDecoder(w.Body).Decode(&candidates); err != nil {
		t.Fatalf("failed to decode: %v", err)
	}
	if len(candidates) != 1 || candidates[0].Mode != "restaurant" {
		t.Fatalf("expected fallback to restaurant candidates, got %+v", candidates)
	}
}

func TestEmptyRepositoryReturnsJSONEmptyArray(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockRestaurants:     []models.Restaurant{},
		MockDishes:          []models.Dish{},
		MockWheelCandidates: []models.WheelCandidate{},
	}
	server := NewServer(cfg, mockRepo)

	req := httptest.NewRequest("GET", "/api/v1/restaurants", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)

	body := strings.TrimSpace(w.Body.String())
	if body != "[]" {
		t.Fatalf("expected JSON [], got %s", body)
	}
}

func TestTelemetryEndpoints(t *testing.T) {
	cfg := config.LoadConfig()
	cfg.AdminAPIKey = "test-admin-secret"
	mockRepo := &db.MockRepository{}
	server := NewServer(cfg, mockRepo)

	// 1. Post telemetry report
	reportPayload := `
	{
		"device_id": "device_ios_01",
		"app_version": "1.0.0",
		"user_feedback": "Crash after spinning",
		"timestamp": "2026-10-11T01:00:00Z",
		"logs": [
			{"timestamp": "2026-10-11T00:59:59Z", "level": "INFO", "tag": "UI", "message": "Spin tapped"},
			{"timestamp": "2026-10-11T01:00:00Z", "level": "ERROR", "tag": "NETWORK", "message": "Socket timeout"}
		]
	}`

	postReq := httptest.NewRequest("POST", "/api/v1/telemetry", strings.NewReader(reportPayload))
	postReq.Header.Set("Content-Type", "application/json")
	postW := httptest.NewRecorder()
	server.Router().ServeHTTP(postW, postReq)

	if postW.Code != http.StatusCreated {
		t.Fatalf("expected 201 Created, got %d: %s", postW.Code, postW.Body.String())
	}

	var resp models.TelemetryResponse
	if err := json.NewDecoder(postW.Body).Decode(&resp); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}

	if resp.Status != "received" || resp.EntriesStored != 2 || resp.ReportID == "" {
		t.Fatalf("unexpected response: %+v", resp)
	}

	// 2. Query telemetry list without key -> 401
	unauthReq := httptest.NewRequest("GET", "/api/v1/telemetry", nil)
	unauthW := httptest.NewRecorder()
	server.Router().ServeHTTP(unauthW, unauthReq)
	if unauthW.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 Unauthorized without admin key, got %d", unauthW.Code)
	}

	// Query telemetry list with valid key -> 200
	listReq := httptest.NewRequest("GET", "/api/v1/telemetry", nil)
	listReq.Header.Set("X-API-Key", "test-admin-secret")
	listW := httptest.NewRecorder()
	server.Router().ServeHTTP(listW, listReq)

	if listW.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", listW.Code)
	}

	var listResp models.TelemetryListResponse
	if err := json.NewDecoder(listW.Body).Decode(&listResp); err != nil {
		t.Fatalf("failed to decode list: %v", err)
	}

	if listResp.Total != 1 || len(listResp.Reports) != 1 || listResp.Reports[0].ID != resp.ReportID {
		t.Fatalf("unexpected list response: %+v", listResp)
	}

	// 3. Query telemetry by ID
	idReq := httptest.NewRequest("GET", "/api/v1/telemetry/"+resp.ReportID, nil)
	idReq.Header.Set("X-API-Key", "test-admin-secret")
	idW := httptest.NewRecorder()
	server.Router().ServeHTTP(idW, idReq)

	if idW.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", idW.Code)
	}

	var singleReport models.TelemetryReport
	if err := json.NewDecoder(idW.Body).Decode(&singleReport); err != nil {
		t.Fatalf("failed to decode single report: %v", err)
	}
	if singleReport.ID != resp.ReportID || singleReport.UserFeedback != "Crash after spinning" {
		t.Fatalf("unexpected single report: %+v", singleReport)
	}

	// 4. Query nonexistent ID -> 404
	badReq := httptest.NewRequest("GET", "/api/v1/telemetry/nonexistent_id", nil)
	badReq.Header.Set("X-API-Key", "test-admin-secret")
	badW := httptest.NewRecorder()
	server.Router().ServeHTTP(badW, badReq)

	if badW.Code != http.StatusNotFound {
		t.Fatalf("expected 404, got %d", badW.Code)
	}

	// 5. Invalid JSON -> 400
	invalidReq := httptest.NewRequest("POST", "/api/v1/telemetry", strings.NewReader("invalid json"))
	invalidW := httptest.NewRecorder()
	server.Router().ServeHTTP(invalidW, invalidReq)

	if invalidW.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", invalidW.Code)
	}
}

func TestReverseGeocodeEndpoint(t *testing.T) {
	cfg := config.LoadConfig()
	mockRepo := &db.MockRepository{
		MockCityState: "Garland, TX",
	}
	server := NewServer(cfg, mockRepo)

	// 1. Success case with lat and lng
	req := httptest.NewRequest("GET", "/api/v1/location/reverse?lat=32.9126&lng=-96.6389", nil)
	w := httptest.NewRecorder()
	server.Router().ServeHTTP(w, req)

	if w.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", w.Code)
	}

	var res models.LocationReverseResponse
	if err := json.NewDecoder(w.Body).Decode(&res); err != nil {
		t.Fatalf("failed to decode response: %v", err)
	}
	if res.DisplayName != "Garland, TX" || res.City != "Garland" || res.State != "TX" {
		t.Fatalf("unexpected reverse geocode response: %+v", res)
	}

	// 2. Missing params -> 400
	reqMissing := httptest.NewRequest("GET", "/api/v1/location/reverse?lat=32.9126", nil)
	wMissing := httptest.NewRecorder()
	server.Router().ServeHTTP(wMissing, reqMissing)
	if wMissing.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for missing lng, got %d", wMissing.Code)
	}

	// 3. Invalid float -> 400
	reqInvalid := httptest.NewRequest("GET", "/api/v1/location/reverse?lat=abc&lng=-96.6389", nil)
	wInvalid := httptest.NewRecorder()
	server.Router().ServeHTTP(wInvalid, reqInvalid)
	if wInvalid.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid lat, got %d", wInvalid.Code)
	}
}

