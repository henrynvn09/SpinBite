package db

import (
	"context"
	"fmt"
	"net/url"

	"github.com/henrynvn09/spinbite/backend/internal/models"
	"github.com/jackc/pgx/v5/pgxpool"
)

type Repository interface {
	Ping(ctx context.Context) error
	GetCuisinesFromDB(ctx context.Context) ([]string, error)
	GetRestaurants(ctx context.Context, cuisine string, lat, lng, radiusMeters float64, limit int) ([]models.Restaurant, error)
	GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error)
	GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int) ([]models.WheelCandidate, error)
}

type PostgresRepository struct {
	pool *pgxpool.Pool
}

func NewPostgresRepository(pool *pgxpool.Pool) *PostgresRepository {
	return &PostgresRepository{pool: pool}
}

func (r *PostgresRepository) Ping(ctx context.Context) error {
	return r.pool.Ping(ctx)
}

func (r *PostgresRepository) GetCuisinesFromDB(ctx context.Context) ([]string, error) {
	// Query distinct cuisines from restaurants table if column exists and has values
	query := `
		SELECT DISTINCT cuisine 
		FROM restaurants 
		WHERE processing_state = 'INDEXED' 
		  AND cuisine IS NOT NULL 
		  AND TRIM(cuisine) != ''
		ORDER BY cuisine ASC;
	`
	rows, err := r.pool.Query(ctx, query)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var cuisines []string
	for rows.Next() {
		var c string
		if err := rows.Scan(&c); err == nil && c != "" {
			cuisines = append(cuisines, c)
		}
	}
	return cuisines, nil
}

func buildMapURL(name, placeID string) string {
	escapedName := url.QueryEscape(name)
	if placeID != "" {
		return fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s&query_place_id=%s", escapedName, placeID)
	}
	return fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s", escapedName)
}

func (r *PostgresRepository) GetRestaurants(ctx context.Context, cuisine string, lat, lng, radiusMeters float64, limit int) ([]models.Restaurant, error) {
	if limit <= 0 {
		limit = 20
	}
	query := `
		SELECT 
			r.id::text,
			r.name,
			r.address,
			COALESCE(r.google_place_id, ''),
			ST_Y(r.location::geometry) as lat,
			ST_X(r.location::geometry) as lng,
			ST_Distance(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography) as dist_m
		FROM restaurants r
		WHERE r.processing_state = 'INDEXED'
		  AND ST_DWithin(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3)
		ORDER BY dist_m ASC
		LIMIT $4;
	`
	rows, err := r.pool.Query(ctx, query, lng, lat, radiusMeters, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var result []models.Restaurant
	for rows.Next() {
		var res models.Restaurant
		var dist float64
		err := rows.Scan(&res.ID, &res.Name, &res.Address, &res.GooglePlaceID, &res.Latitude, &res.Longitude, &dist)
		if err != nil {
			continue
		}
		res.Rating = 4.5
		res.ReviewCount = 120
		res.PriceLevel = 2
		res.DistanceMeters = &dist
		res.MapURL = buildMapURL(res.Name, res.GooglePlaceID)
		result = append(result, res)
	}
	return result, nil
}

func (r *PostgresRepository) GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error) {
	if limit <= 0 {
		limit = 20
	}
	query := `
		SELECT 
			d.id::text,
			d.name,
			d.canonical_dish,
			d.description,
			d.base_price,
			r.id::text as rest_id,
			r.name as rest_name,
			COALESCE(r.google_place_id, '')
		FROM dishes d
		JOIN menus m ON d.menu_id = m.id
		JOIN restaurants r ON m.restaurant_id = r.id
		WHERE m.is_current = true
		  AND r.processing_state = 'INDEXED'
		  AND ST_DWithin(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3)
		LIMIT $4;
	`
	rows, err := r.pool.Query(ctx, query, lng, lat, radiusMeters, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var dishes []models.Dish
	for rows.Next() {
		var d models.Dish
		err := rows.Scan(&d.ID, &d.Name, &d.CanonicalDish, &d.Description, &d.BasePrice, &d.RestaurantID, &d.RestaurantName, &d.GooglePlaceID)
		if err != nil {
			continue
		}
		d.Rating = 4.5
		d.MapURL = buildMapURL(d.RestaurantName, d.GooglePlaceID)
		dishes = append(dishes, d)
	}
	return dishes, nil
}

func (r *PostgresRepository) GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int) ([]models.WheelCandidate, error) {
	if count <= 0 {
		count = 8
	}

	var candidates []models.WheelCandidate
	switch mode {
	case "restaurant":
		restaurants, err := r.GetRestaurants(ctx, cuisine, lat, lng, radiusMeters, count*2)
		if err != nil {
			return nil, err
		}
		for i, res := range restaurants {
			if i >= count {
				break
			}
			candidates = append(candidates, models.WheelCandidate{
				ID:          res.ID,
				Title:       res.Name,
				Subtitle:    res.Address,
				Mode:        "restaurant",
				Rating:      res.Rating,
				ReviewCount: res.ReviewCount,
				MapURL:      res.MapURL,
			})
		}
	case "dish":
		dishes, err := r.GetDishes(ctx, cuisine, dietary, lat, lng, radiusMeters, count*2)
		if err != nil {
			return nil, err
		}
		for i, d := range dishes {
			if i >= count {
				break
			}
			sub := d.RestaurantName
			if d.BasePrice != nil && *d.BasePrice > 0 {
				sub = fmt.Sprintf("%s • $%.2f", d.RestaurantName, *d.BasePrice)
			}
			candidates = append(candidates, models.WheelCandidate{
				ID:       d.ID,
				Title:    d.Name,
				Subtitle: sub,
				Mode:     "dish",
				Rating:   d.Rating,
				Price:    d.BasePrice,
				MapURL:   d.MapURL,
			})
		}
	default:
		// Default to restaurants
		return r.GetWheelCandidates(ctx, "restaurant", cuisine, dietary, lat, lng, radiusMeters, count)
	}

	return candidates, nil
}
