package db

import (
	"context"

	"github.com/henrynvn09/spinbite/backend/internal/models"
)

type MockRepository struct {
	PingError          error
	MockCuisines       []string
	MockRestaurants    []models.Restaurant
	MockDishes         []models.Dish
	MockWheelCandidates []models.WheelCandidate
}

func (m *MockRepository) Ping(ctx context.Context) error {
	return m.PingError
}

func (m *MockRepository) GetCuisinesFromDB(ctx context.Context) ([]string, error) {
	return m.MockCuisines, nil
}

func (m *MockRepository) GetRestaurants(ctx context.Context, cuisine string, lat, lng, radiusMeters float64, limit int) ([]models.Restaurant, error) {
	return m.MockRestaurants, nil
}

func (m *MockRepository) GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error) {
	return m.MockDishes, nil
}

func (m *MockRepository) GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int) ([]models.WheelCandidate, error) {
	if len(m.MockWheelCandidates) > 0 {
		return m.MockWheelCandidates, nil
	}
	return []models.WheelCandidate{
		{ID: "1", Title: "Pho Saigon", Subtitle: "Vietnamese", Mode: "restaurant", Rating: 4.8},
		{ID: "2", Title: "Taqueria Los Gallos", Subtitle: "Mexican", Mode: "restaurant", Rating: 4.7},
	}, nil
}
