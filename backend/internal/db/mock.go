package db

import (
	"context"
	"sync"

	"github.com/henrynvn09/spinbite/backend/internal/models"
)

type MockRepository struct {
	mu                  sync.RWMutex
	PingError           error
	MockCuisines        []string
	MockRestaurants     []models.Restaurant
	MockDishes          []models.Dish
	MockWheelCandidates []models.WheelCandidate
	TelemetryReports    []models.TelemetryReport
	MockCachedPlaces    []models.WheelCandidate
	MockIsCovered       bool
	MockCityState       string
	SavedScans          []MockScanRecord
}

type MockScanRecord struct {
	Lat        float64
	Lng        float64
	Radius     float64
	Candidates []models.WheelCandidate
}

func (m *MockRepository) Ping(ctx context.Context) error {
	return m.PingError
}

func (m *MockRepository) EnsureSchema(ctx context.Context) error {
	return nil
}

func (m *MockRepository) GetCuisinesFromDB(ctx context.Context) ([]string, error) {
	if m.MockCuisines == nil {
		return []string{}, nil
	}
	return m.MockCuisines, nil
}

func (m *MockRepository) GetRestaurants(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int, dish ...string) ([]models.Restaurant, error) {
	if m.MockRestaurants == nil {
		return []models.Restaurant{}, nil
	}
	return m.MockRestaurants, nil
}

func (m *MockRepository) GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error) {
	if m.MockDishes == nil {
		return []models.Dish{}, nil
	}
	return m.MockDishes, nil
}

func (m *MockRepository) GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int, dish ...string) ([]models.WheelCandidate, error) {
	if m.MockWheelCandidates != nil {
		return m.MockWheelCandidates, nil
	}
	return []models.WheelCandidate{
		{ID: "1", Title: "Pho Saigon", Subtitle: "Vietnamese", Mode: "restaurant", Rating: 4.8},
		{ID: "2", Title: "Taqueria Los Gallos", Subtitle: "Mexican", Mode: "restaurant", Rating: 4.7},
	}, nil
}

func (m *MockRepository) StoreTelemetry(ctx context.Context, report models.TelemetryReport) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.TelemetryReports = append(m.TelemetryReports, report)
	return nil
}

func (m *MockRepository) GetTelemetry(ctx context.Context, limit int) ([]models.TelemetryReport, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	if limit <= 0 || limit > len(m.TelemetryReports) {
		limit = len(m.TelemetryReports)
	}
	result := make([]models.TelemetryReport, 0, limit)
	for i := len(m.TelemetryReports) - 1; i >= 0 && len(result) < limit; i-- {
		result = append(result, m.TelemetryReports[i])
	}
	return result, nil
}

func (m *MockRepository) GetTelemetryByID(ctx context.Context, id string) (*models.TelemetryReport, error) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	for _, report := range m.TelemetryReports {
		if report.ID == id {
			cpy := report
			return &cpy, nil
		}
	}
	return nil, nil
}

func (m *MockRepository) SaveGooglePlacesScan(ctx context.Context, lat, lng, radiusMeters float64, candidates []models.WheelCandidate) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.SavedScans = append(m.SavedScans, MockScanRecord{
		Lat:        lat,
		Lng:        lng,
		Radius:     radiusMeters,
		Candidates: candidates,
	})
	return nil
}

func (m *MockRepository) GetSavedScans() []MockScanRecord {
	m.mu.RLock()
	defer m.mu.RUnlock()
	res := make([]MockScanRecord, len(m.SavedScans))
	copy(res, m.SavedScans)
	return res
}

func (m *MockRepository) GetCachedGooglePlaces(ctx context.Context, lat, lng, radiusMeters float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, bool, error) {
	if m.MockCachedPlaces != nil {
		filtered := []models.WheelCandidate{}
		for _, c := range m.MockCachedPlaces {
			if minRating > 0 && c.Rating < minRating {
				continue
			}
			if minReviews > 0 && c.ReviewCount < minReviews {
				continue
			}
			filtered = append(filtered, c)
			if count > 0 && len(filtered) >= count {
				break
			}
		}
		return filtered, m.MockIsCovered && len(filtered) > 0, nil
	}
	return []models.WheelCandidate{}, false, nil
}

func (m *MockRepository) GetNearestCityState(ctx context.Context, lat, lng float64) (string, error) {
	if m.MockCityState != "" {
		return m.MockCityState, nil
	}
	return "Garland, TX", nil
}

