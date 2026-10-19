package db

import (
	"context"
	"encoding/json"
	"fmt"
	"math"
	"math/rand"
	"net/url"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/models"
	"github.com/jackc/pgx/v5/pgxpool"
)

func RoundCoord(val float64) float64 {
	return math.Round(val*100000) / 100000
}

func roundCoord(val float64) float64 {
	return RoundCoord(val)
}

type Repository interface {
	Ping(ctx context.Context) error
	EnsureSchema(ctx context.Context) error
	GetCuisinesFromDB(ctx context.Context) ([]string, error)
	GetRestaurants(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int, dish ...string) ([]models.Restaurant, error)
	GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error)
	GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int, dish ...string) ([]models.WheelCandidate, error)
	StoreTelemetry(ctx context.Context, report models.TelemetryReport) error
	GetTelemetry(ctx context.Context, limit int) ([]models.TelemetryReport, error)
	GetTelemetryByID(ctx context.Context, id string) (*models.TelemetryReport, error)
	SaveGooglePlacesScan(ctx context.Context, lat, lng, radiusMeters float64, candidates []models.WheelCandidate) error
	GetCachedGooglePlaces(ctx context.Context, lat, lng, radiusMeters float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, bool, error)
	GetNearestCityState(ctx context.Context, lat, lng float64) (string, error)
}

type PostgresRepository struct {
	pool        *pgxpool.Pool
	telemetryMu sync.RWMutex
	telemetry   []models.TelemetryReport
}

func NewPostgresRepository(pool *pgxpool.Pool) *PostgresRepository {
	return &PostgresRepository{
		pool:      pool,
		telemetry: make([]models.TelemetryReport, 0),
	}
}

func (r *PostgresRepository) Ping(ctx context.Context) error {
	return r.pool.Ping(ctx)
}

func (r *PostgresRepository) EnsureSchema(ctx context.Context) error {
	query := `
		ALTER TABLE restaurants
			ADD COLUMN IF NOT EXISTS cuisine VARCHAR(100),
			ADD COLUMN IF NOT EXISTS rating NUMERIC(3, 2) DEFAULT 4.5,
			ADD COLUMN IF NOT EXISTS review_count INTEGER DEFAULT 0,
			ADD COLUMN IF NOT EXISTS price_level SMALLINT DEFAULT 2,
			ADD COLUMN IF NOT EXISTS is_vegetarian BOOLEAN DEFAULT false,
			ADD COLUMN IF NOT EXISTS is_vegan BOOLEAN DEFAULT false,
			ADD COLUMN IF NOT EXISTS is_halal BOOLEAN DEFAULT false,
			ADD COLUMN IF NOT EXISTS is_gluten_free BOOLEAN DEFAULT false;

		CREATE INDEX IF NOT EXISTS idx_restaurants_cuisine 
			ON restaurants (cuisine) 
			WHERE processing_state = 'INDEXED';

		CREATE INDEX IF NOT EXISTS idx_restaurants_rating 
			ON restaurants (rating DESC) 
			WHERE processing_state = 'INDEXED';

		CREATE TABLE IF NOT EXISTS google_places_cache (
			place_id VARCHAR(255) PRIMARY KEY,
			name VARCHAR(255) NOT NULL,
			address TEXT,
			rating NUMERIC(3, 2) DEFAULT 4.5,
			review_count INTEGER DEFAULT 0,
			price_level SMALLINT DEFAULT 2,
			location geography(Point, 4326) NOT NULL,
			created_at TIMESTAMPTZ DEFAULT NOW(),
			updated_at TIMESTAMPTZ DEFAULT NOW()
		);

		CREATE INDEX IF NOT EXISTS idx_google_places_cache_location
			ON google_places_cache USING GIST (location);

		CREATE INDEX IF NOT EXISTS idx_google_places_cache_rating_reviews
			ON google_places_cache (rating DESC, review_count DESC);

		CREATE TABLE IF NOT EXISTS google_places_scans (
			id BIGSERIAL PRIMARY KEY,
			location geography(Point, 4326) NOT NULL,
			radius_meters FLOAT8 NOT NULL,
			scanned_at TIMESTAMPTZ DEFAULT NOW()
		);

		CREATE INDEX IF NOT EXISTS idx_google_places_scans_location
			ON google_places_scans USING GIST (location);

		CREATE TABLE IF NOT EXISTS telemetry_reports (
			id VARCHAR(64) PRIMARY KEY,
			device_id VARCHAR(255),
			app_version VARCHAR(64),
			user_feedback TEXT,
			timestamp TIMESTAMPTZ,
			log_count INTEGER DEFAULT 0,
			logs JSONB DEFAULT '[]'::jsonb,
			received_at TIMESTAMPTZ DEFAULT NOW()
		);

		CREATE INDEX IF NOT EXISTS idx_telemetry_reports_received_at
			ON telemetry_reports (received_at DESC);
	`
	_, err := r.pool.Exec(ctx, query)
	return err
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

	cuisines := []string{}
	for rows.Next() {
		var c string
		if err := rows.Scan(&c); err == nil && c != "" {
			cuisines = append(cuisines, c)
		}
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return cuisines, nil
}

var hexPairRegex = regexp.MustCompile(`^0x[0-9a-fA-F]+:0x[0-9a-fA-F]+$`)

func BuildMapURL(name, address, placeID string, lat, lng float64) string {
	cleanName := strings.TrimSpace(name)
	cleanAddress := strings.TrimSpace(address)
	cleanPlaceID := strings.TrimSpace(placeID)

	if cleanName == "" && cleanAddress == "" && cleanPlaceID == "" && (lat == 0 && lng == 0) {
		return ""
	}

	// 1. Direct Place URL using Google decimal CID for hex feature IDs (0x...:0x...).
	// 99.98% of restaurants in the database use this format.
	if hexPairRegex.MatchString(cleanPlaceID) {
		parts := strings.Split(cleanPlaceID, ":")
		if len(parts) == 2 {
			if cid, err := strconv.ParseUint(strings.TrimPrefix(parts[1], "0x"), 16, 64); err == nil {
				return fmt.Sprintf("https://maps.google.com/?cid=%d", cid)
			}
		}
	}

	// 2. Direct Place URL for standard Google Places API Place IDs (ChIJ...)
	if strings.HasPrefix(cleanPlaceID, "ChIJ") {
		query := cleanName
		if query == "" {
			query = cleanAddress
		}
		if query == "" {
			query = "Restaurant"
		}
		return fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s&query_place_id=%s", url.QueryEscape(query), url.QueryEscape(cleanPlaceID))
	}

	// 3. Fallback for custom or sample place IDs (e.g. clean address or name query)
	var queryText string
	if cleanAddress != "" {
		if cleanName != "" && strings.Contains(strings.ToLower(cleanAddress), strings.ToLower(cleanName)) {
			queryText = cleanAddress
		} else if cleanName != "" {
			queryText = fmt.Sprintf("%s, %s", cleanName, cleanAddress)
		} else {
			queryText = cleanAddress
		}
	} else if cleanName != "" {
		queryText = cleanName
	} else if lat != 0 || lng != 0 {
		queryText = fmt.Sprintf("%.5f,%.5f", roundCoord(lat), roundCoord(lng))
	}

	if strings.TrimSpace(queryText) == "" {
		return ""
	}

	return fmt.Sprintf("https://www.google.com/maps/search/?api=1&query=%s", url.QueryEscape(queryText))
}

func buildMapURL(name, address, placeID string, lat, lng float64) string {
	return BuildMapURL(name, address, placeID, lat, lng)
}

func (r *PostgresRepository) GetRestaurants(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int, dish ...string) ([]models.Restaurant, error) {
	if limit <= 0 {
		limit = 20
	}
	var conditions []string
	conditions = append(conditions, "r.processing_state = 'INDEXED'")
	conditions = append(conditions, "ST_DWithin(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3)")

	args := []any{lng, lat, radiusMeters}
	if cuisine != "" {
		cuisines := parseCommaSeparated(cuisine)
		if len(cuisines) == 1 {
			args = append(args, cuisines[0])
			conditions = append(conditions, fmt.Sprintf("r.cuisine = $%d", len(args)))
		} else if len(cuisines) > 1 {
			args = append(args, cuisines)
			conditions = append(conditions, fmt.Sprintf("r.cuisine = ANY($%d)", len(args)))
		}
	}
	if len(dish) > 0 && dish[0] != "" {
		cleanedDish := strings.ReplaceAll(dish[0], "%", "\\%")
		cleanedDish = strings.ReplaceAll(cleanedDish, "_", "\\_")
		args = append(args, "%"+cleanedDish+"%")
		conditions = append(conditions, fmt.Sprintf("EXISTS (SELECT 1 FROM menus m JOIN dishes d ON d.menu_id = m.id WHERE m.restaurant_id = r.id AND m.is_current = true AND (d.is_quarantined = false OR d.is_quarantined IS NULL) AND (d.name ILIKE $%d OR d.canonical_dish ILIKE $%d))", len(args), len(args)))
	}
	for _, diet := range dietary {
		upper := strings.ToUpper(strings.TrimSpace(diet))
		switch models.DietaryFlag(upper) {
		case models.DietaryHalal:
			conditions = append(conditions, "r.is_halal = true")
		case models.DietaryVegan:
			conditions = append(conditions, "r.is_vegan = true")
		case models.DietaryVegetarian:
			conditions = append(conditions, "r.is_vegetarian = true")
		case models.DietaryGlutenFree:
			conditions = append(conditions, "r.is_gluten_free = true")
		}
	}
	args = append(args, limit)
	limitPlaceholder := fmt.Sprintf("$%d", len(args))

	query := fmt.Sprintf(`
		SELECT 
			r.id::text,
			r.name,
			r.address,
			COALESCE(r.google_place_id, ''),
			COALESCE(r.cuisine, ''),
			COALESCE(r.rating, 4.5)::float8,
			COALESCE(r.review_count, 0),
			COALESCE(r.price_level, 2),
			ST_Y(r.location::geometry) as lat,
			ST_X(r.location::geometry) as lng,
			ST_Distance(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography) as dist_m
		FROM restaurants r
		WHERE %s
		ORDER BY r.rating DESC, r.review_count DESC
		LIMIT %s;
	`, strings.Join(conditions, " AND "), limitPlaceholder)

	rows, err := r.pool.Query(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	result := []models.Restaurant{}
	for rows.Next() {
		var res models.Restaurant
		var cuisineStr string
		var dist float64
		err := rows.Scan(
			&res.ID,
			&res.Name,
			&res.Address,
			&res.GooglePlaceID,
			&cuisineStr,
			&res.Rating,
			&res.ReviewCount,
			&res.PriceLevel,
			&res.Latitude,
			&res.Longitude,
			&dist,
		)
		if err != nil {
			continue
		}
		if cuisineStr != "" {
			res.Cuisine = &cuisineStr
		}
		res.DistanceMeters = &dist
		res.MapURL = buildMapURL(res.Name, res.Address, res.GooglePlaceID, res.Latitude, res.Longitude)
		result = append(result, res)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return result, nil
}

func (r *PostgresRepository) GetDishes(ctx context.Context, cuisine string, dietary []string, lat, lng, radiusMeters float64, limit int) ([]models.Dish, error) {
	if limit <= 0 {
		limit = 20
	}
	var restConditions []string
	restConditions = append(restConditions, "r.processing_state = 'INDEXED'")
	restConditions = append(restConditions, "ST_DWithin(r.location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3)")

	args := []any{lng, lat, radiusMeters}
	if cuisine != "" {
		cuisines := parseCommaSeparated(cuisine)
		if len(cuisines) == 1 {
			args = append(args, cuisines[0])
			restConditions = append(restConditions, fmt.Sprintf("r.cuisine = $%d", len(args)))
		} else if len(cuisines) > 1 {
			args = append(args, cuisines)
			restConditions = append(restConditions, fmt.Sprintf("r.cuisine = ANY($%d)", len(args)))
		}
	}

	var dishConditions []string
	dishConditions = append(dishConditions, "m.is_current = true")
	dishConditions = append(dishConditions, "(d.is_quarantined = false OR d.is_quarantined IS NULL)")
	dishConditions = append(dishConditions, "d.name ~* '^[a-zA-Z]'")
	dishConditions = append(dishConditions, "LENGTH(TRIM(d.name)) BETWEEN 3 AND 50")
	dishConditions = append(dishConditions, "d.name !~ '\\.'")
	dishConditions = append(dishConditions, "d.name !~ '^[A-Z\\s]{6,}$'")
	dishConditions = append(dishConditions, "d.name !~* '\\y(cal|calorie|calories|hour|hours|am|pm|mon|tue|wed|thu|fri|sat|sun|order|orders|menu|nutrition|review|reviews|star|stars|term|terms|privacy|policy|tax|tip|fee|cookie|copyright|reserved|phone|tel|http|www|small|medium|large|extra|extras|side|sides|add|side of|choice of|select|beverage|drink|drinks|beer|beers|btl|bottle|can|draft|cider|seltzer|wine|cocktail|vodka|whiskey|tequila|rum|soda|sprite|pepsi|coke|fanta|juice)\\y'")

	for _, diet := range dietary {
		upper := strings.ToUpper(strings.TrimSpace(diet))
		var flagType string
		var venueCol string
		switch models.DietaryFlag(upper) {
		case models.DietaryHalal:
			flagType, venueCol = "HALAL", "r.is_halal"
		case models.DietaryVegan:
			flagType, venueCol = "VEGAN", "r.is_vegan"
		case models.DietaryVegetarian:
			flagType, venueCol = "VEGETARIAN", "r.is_vegetarian"
		case models.DietaryGlutenFree:
			flagType, venueCol = "GLUTEN_FREE", "r.is_gluten_free"
		}
		if flagType != "" {
			restConditions = append(restConditions, fmt.Sprintf("(%s = true OR EXISTS (SELECT 1 FROM menus m_d JOIN dishes d_d ON d_d.menu_id = m_d.id JOIN dietary_flags df_d ON df_d.dish_id = d_d.id WHERE m_d.restaurant_id = r.id AND m_d.is_current = true AND (d_d.is_quarantined = false OR d_d.is_quarantined IS NULL) AND df_d.flag_type = '%s'))", venueCol, flagType))
			dishConditions = append(dishConditions, fmt.Sprintf("(EXISTS (SELECT 1 FROM dietary_flags df WHERE df.dish_id = d.id AND df.flag_type = '%s') OR tr.%s = true)", flagType, strings.TrimPrefix(venueCol, "r.")))
		}
	}
	args = append(args, limit)
	limitPlaceholder := fmt.Sprintf("$%d", len(args))

	query := fmt.Sprintf(`
		WITH top_restaurants AS (
			SELECT r.id, r.name, r.address, ST_Y(r.location::geometry) as lat, ST_X(r.location::geometry) as lng, r.rating, r.google_place_id, r.is_halal, r.is_vegan, r.is_vegetarian, r.is_gluten_free
			FROM restaurants r
			WHERE %s
			ORDER BY r.rating DESC, r.review_count DESC
			LIMIT 300
		),
		candidate_dishes AS (
			SELECT DISTINCT ON (LOWER(COALESCE(NULLIF(d.canonical_dish, ''), d.name)))
				d.id::text as id,
				d.name as name,
				d.canonical_dish as canonical_dish,
				d.description as description,
				d.base_price as base_price,
				tr.id::text as rest_id,
				tr.name as rest_name,
				COALESCE(tr.address, '') as rest_address,
				COALESCE(tr.lat, 0)::float8 as rest_lat,
				COALESCE(tr.lng, 0)::float8 as rest_lng,
				COALESCE(tr.google_place_id, '') as google_place_id,
				COALESCE(tr.rating, 4.5)::float8 as rating
			FROM dishes d
			JOIN menus m ON d.menu_id = m.id
			JOIN top_restaurants tr ON m.restaurant_id = tr.id
			WHERE %s
			ORDER BY LOWER(COALESCE(NULLIF(d.canonical_dish, ''), d.name)), (COALESCE(d.base_price, 0) >= 2.0) DESC, tr.rating DESC
		)
		SELECT
			id,
			name,
			canonical_dish,
			description,
			base_price,
			rest_id,
			rest_name,
			rest_address,
			rest_lat,
			rest_lng,
			google_place_id,
			rating
		FROM candidate_dishes
		ORDER BY (COALESCE(base_price, 0) >= 2.0) DESC, rating DESC, RANDOM()
		LIMIT %s;
	`, strings.Join(restConditions, " AND "), strings.Join(dishConditions, " AND "), limitPlaceholder)

	rows, err := r.pool.Query(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	dishes := []models.Dish{}
	for rows.Next() {
		var d models.Dish
		var restAddress string
		var restLat, restLng float64
		err := rows.Scan(
			&d.ID,
			&d.Name,
			&d.CanonicalDish,
			&d.Description,
			&d.BasePrice,
			&d.RestaurantID,
			&d.RestaurantName,
			&restAddress,
			&restLat,
			&restLng,
			&d.GooglePlaceID,
			&d.Rating,
		)
		if err != nil {
			continue
		}
		d.RestaurantAddress = restAddress
		if restLat != 0 || restLng != 0 {
			d.Latitude = &restLat
			d.Longitude = &restLng
		}
		d.MapURL = buildMapURL(d.RestaurantName, restAddress, d.GooglePlaceID, restLat, restLng)
		dishes = append(dishes, d)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return dishes, nil
}

func (r *PostgresRepository) GetWheelCandidates(ctx context.Context, mode string, cuisine string, dietary []string, lat, lng, radiusMeters float64, count int, dish ...string) ([]models.WheelCandidate, error) {
	if count <= 0 {
		count = models.DefaultCandidateCount
	}

	dishFilter := ""
	if len(dish) > 0 {
		dishFilter = dish[0]
	}

	candidates := []models.WheelCandidate{}
	switch models.SpinMode(mode) {
	case models.SpinModeRestaurant:
		restaurants, err := r.GetRestaurants(ctx, cuisine, dietary, lat, lng, radiusMeters, count*3, dishFilter)
		if err != nil {
			return nil, err
		}
		// Randomly sample from top qualified pool to prevent stagnation
		rand.Shuffle(len(restaurants), func(i, j int) {
			restaurants[i], restaurants[j] = restaurants[j], restaurants[i]
		})
		for i, res := range restaurants {
			if i >= count {
				break
			}
			rLat := roundCoord(res.Latitude)
			rLng := roundCoord(res.Longitude)
			candidates = append(candidates, models.WheelCandidate{
				ID:          res.ID,
				Title:       res.Name,
				Subtitle:    res.Address,
				Mode:        string(models.SpinModeRestaurant),
				Rating:      res.Rating,
				ReviewCount: res.ReviewCount,
				MapURL:      res.MapURL,
				Latitude:    &rLat,
				Longitude:   &rLng,
			})
		}
	case models.SpinModeDish:
		dishes, err := r.GetDishes(ctx, cuisine, dietary, lat, lng, radiusMeters, count*3)
		if err != nil {
			return nil, err
		}
		// Randomly sample from diverse top dishes
		rand.Shuffle(len(dishes), func(i, j int) {
			dishes[i], dishes[j] = dishes[j], dishes[i]
		})
		for i, d := range dishes {
			if i >= count {
				break
			}
			sub := d.RestaurantName
			if d.BasePrice != nil && *d.BasePrice > 0 {
				sub = fmt.Sprintf("%s • $%.2f", d.RestaurantName, *d.BasePrice)
			}
			var dLat, dLng *float64
			if d.Latitude != nil && d.Longitude != nil {
				rl1 := roundCoord(*d.Latitude)
				rl2 := roundCoord(*d.Longitude)
				dLat = &rl1
				dLng = &rl2
			}
			candidates = append(candidates, models.WheelCandidate{
				ID:        d.ID,
				Title:     d.Name,
				Subtitle:  sub,
				Mode:      string(models.SpinModeDish),
				Rating:    d.Rating,
				Price:     d.BasePrice,
				MapURL:    d.MapURL,
				Latitude:  dLat,
				Longitude: dLng,
			})
		}
	default:
		// Default to restaurants
		return r.GetWheelCandidates(ctx, string(models.SpinModeRestaurant), cuisine, dietary, lat, lng, radiusMeters, count, dishFilter)
	}

	return candidates, nil
}

func (r *PostgresRepository) StoreTelemetry(ctx context.Context, report models.TelemetryReport) error {
	r.telemetryMu.Lock()
	if len(r.telemetry) >= 100 {
		r.telemetry = r.telemetry[1:]
	}
	r.telemetry = append(r.telemetry, report)
	r.telemetryMu.Unlock()

	if r.pool == nil {
		return nil
	}

	logsJSON, err := json.Marshal(report.Logs)
	if err != nil {
		logsJSON = []byte("[]")
	}

	var ts any = nil
	if report.Timestamp != "" {
		if parsed, err := time.Parse(time.RFC3339, report.Timestamp); err == nil {
			ts = parsed
		}
	}

	query := `
		INSERT INTO telemetry_reports (id, device_id, app_version, user_feedback, timestamp, log_count, logs, received_at)
		VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
		ON CONFLICT (id) DO NOTHING;
	`
	_, _ = r.pool.Exec(ctx, query, report.ID, report.DeviceID, report.AppVersion, report.UserFeedback, ts, report.LogCount, logsJSON)
	return nil
}

func (r *PostgresRepository) GetTelemetry(ctx context.Context, limit int) ([]models.TelemetryReport, error) {
	if limit <= 0 {
		limit = 50
	}
	if r.pool != nil {
		query := `
			SELECT id, COALESCE(device_id, ''), COALESCE(app_version, ''), COALESCE(user_feedback, ''),
			       COALESCE(to_char(timestamp, 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), ''),
			       log_count, logs,
			       to_char(received_at, 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
			FROM telemetry_reports
			ORDER BY received_at DESC
			LIMIT $1;
		`
		rows, err := r.pool.Query(ctx, query, limit)
		if err == nil {
			defer rows.Close()
			var reports []models.TelemetryReport
			for rows.Next() {
				var rep models.TelemetryReport
				var logsRaw []byte
				if err := rows.Scan(&rep.ID, &rep.DeviceID, &rep.AppVersion, &rep.UserFeedback, &rep.Timestamp, &rep.LogCount, &logsRaw, &rep.ReceivedAt); err == nil {
					_ = json.Unmarshal(logsRaw, &rep.Logs)
					reports = append(reports, rep)
				}
			}
			if len(reports) > 0 || rows.Err() == nil {
				return reports, nil
			}
		}
	}

	r.telemetryMu.RLock()
	defer r.telemetryMu.RUnlock()
	if limit > len(r.telemetry) {
		limit = len(r.telemetry)
	}
	result := make([]models.TelemetryReport, 0, limit)
	for i := len(r.telemetry) - 1; i >= 0 && len(result) < limit; i-- {
		result = append(result, r.telemetry[i])
	}
	return result, nil
}

func (r *PostgresRepository) GetTelemetryByID(ctx context.Context, id string) (*models.TelemetryReport, error) {
	if r.pool != nil {
		query := `
			SELECT id, COALESCE(device_id, ''), COALESCE(app_version, ''), COALESCE(user_feedback, ''),
			       COALESCE(to_char(timestamp, 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), ''),
			       log_count, logs,
			       to_char(received_at, 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
			FROM telemetry_reports
			WHERE id = $1;
		`
		var rep models.TelemetryReport
		var logsRaw []byte
		err := r.pool.QueryRow(ctx, query, id).Scan(&rep.ID, &rep.DeviceID, &rep.AppVersion, &rep.UserFeedback, &rep.Timestamp, &rep.LogCount, &logsRaw, &rep.ReceivedAt)
		if err == nil {
			_ = json.Unmarshal(logsRaw, &rep.Logs)
			return &rep, nil
		}
	}

	r.telemetryMu.RLock()
	defer r.telemetryMu.RUnlock()
	for _, report := range r.telemetry {
		if report.ID == id {
			cpy := report
			return &cpy, nil
		}
	}
	return nil, nil
}

func parseCommaSeparated(s string) []string {
	parts := strings.Split(s, ",")
	var result []string
	for _, p := range parts {
		trimmed := strings.TrimSpace(p)
		if trimmed != "" {
			result = append(result, trimmed)
		}
	}
	return result
}

func (r *PostgresRepository) GetCachedGooglePlaces(ctx context.Context, lat, lng, radiusMeters float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, bool, error) {
	if count <= 0 {
		count = 20
	}

	// 1. Check if an active scan covers this area (< 365 days)
	coverageQuery := `
		SELECT 1 FROM google_places_scans
		WHERE scanned_at > NOW() - INTERVAL '365 days'
		  AND ST_Distance(location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography) + $3 <= radius_meters
		LIMIT 1;
	`
	var exists int
	err := r.pool.QueryRow(ctx, coverageQuery, lng, lat, radiusMeters).Scan(&exists)
	scanCovered := (err == nil && exists == 1)

	// 2. Query matching cached places
	placesQuery := `
		SELECT 
			place_id,
			name,
			address,
			COALESCE(rating, 4.5)::float8,
			COALESCE(review_count, 0),
			COALESCE(price_level, 2),
			ST_Y(location::geometry) as lat,
			ST_X(location::geometry) as lng
		FROM google_places_cache
		WHERE ST_DWithin(location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3)
		  AND COALESCE(rating, 4.5) >= $4
		  AND COALESCE(review_count, 0) >= $5
		ORDER BY RANDOM()
		LIMIT $6;
	`
	rows, err := r.pool.Query(ctx, placesQuery, lng, lat, radiusMeters, minRating, minReviews, count)
	if err != nil {
		return nil, false, err
	}
	defer rows.Close()

	candidates := []models.WheelCandidate{}
	for rows.Next() {
		var placeID, name, address string
		var rating float64
		var reviewCount, priceLevel int
		var pLat, pLng float64

		if err := rows.Scan(&placeID, &name, &address, &rating, &reviewCount, &priceLevel, &pLat, &pLng); err != nil {
			continue
		}

		price := float64(priceLevel * 15)
		if price <= 0 {
			price = 15.0
		}
		mapURL := buildMapURL(name, address, placeID, pLat, pLng)

		roundLat := roundCoord(pLat)
		roundLng := roundCoord(pLng)
		candidates = append(candidates, models.WheelCandidate{
			ID:          "gp_" + placeID,
			Title:       name,
			Subtitle:    address,
			Mode:        string(models.SpinModeRestaurant),
			Rating:      rating,
			ReviewCount: reviewCount,
			Price:       &price,
			MapURL:      mapURL,
			Latitude:    &roundLat,
			Longitude:   &roundLng,
		})
	}
	if err := rows.Err(); err != nil {
		return nil, false, err
	}

	// An area is only considered covered by the cache if:
	// 1. We found enough candidates (>= count), OR
	// 2. An active scan covered it AND we found at least some candidates (> 0).
	// An empty candidate list (0 places) MUST NEVER be reported as isCovered = true.
	isCovered := (scanCovered && len(candidates) > 0) || (len(candidates) >= count)

	return candidates, isCovered, nil
}

func (r *PostgresRepository) SaveGooglePlacesScan(ctx context.Context, lat, lng, radiusMeters float64, candidates []models.WheelCandidate) error {
	if len(candidates) == 0 {
		return nil
	}

	scanQuery := `
		INSERT INTO google_places_scans (location, radius_meters, scanned_at)
		VALUES (ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography, $3, NOW());
	`
	if _, err := r.pool.Exec(ctx, scanQuery, lng, lat, radiusMeters); err != nil {
		return err
	}

	var placeIDs, names, addresses []string
	var ratings, lngs, lats []float64
	var reviewCounts, priceLevels []int

	seenPlaceIDs := make(map[string]bool)
	for _, c := range candidates {
		cleanPlaceID := strings.TrimPrefix(c.ID, "gp_")
		if cleanPlaceID == "" || seenPlaceIDs[cleanPlaceID] {
			continue
		}
		seenPlaceIDs[cleanPlaceID] = true
		cLat := lat
		cLng := lng
		if c.Latitude != nil && c.Longitude != nil && (*c.Latitude != 0 || *c.Longitude != 0) {
			cLat = *c.Latitude
			cLng = *c.Longitude
		}
		priceLevel := 2
		if c.Price != nil && *c.Price > 0 {
			priceLevel = int(*c.Price / 15.0)
			if priceLevel < 1 {
				priceLevel = 1
			} else if priceLevel > 4 {
				priceLevel = 4
			}
		}

		placeIDs = append(placeIDs, cleanPlaceID)
		names = append(names, c.Title)
		addresses = append(addresses, c.Subtitle)
		ratings = append(ratings, c.Rating)
		reviewCounts = append(reviewCounts, c.ReviewCount)
		priceLevels = append(priceLevels, priceLevel)
		lngs = append(lngs, cLng)
		lats = append(lats, cLat)
	}

	if len(placeIDs) == 0 {
		return nil
	}

	batchUpsert := `
		INSERT INTO google_places_cache (place_id, name, address, rating, review_count, price_level, location, updated_at)
		SELECT
			u.place_id, u.name, u.address, u.rating, u.review_count, u.price_level,
			ST_SetSRID(ST_MakePoint(u.lng, u.lat), 4326)::geography,
			NOW()
		FROM UNNEST($1::text[], $2::text[], $3::text[], $4::float8[], $5::int[], $6::int[], $7::float8[], $8::float8[])
		AS u(place_id, name, address, rating, review_count, price_level, lng, lat)
		ON CONFLICT (place_id) DO UPDATE SET
			name = EXCLUDED.name,
			address = EXCLUDED.address,
			rating = EXCLUDED.rating,
			review_count = EXCLUDED.review_count,
			price_level = EXCLUDED.price_level,
			location = EXCLUDED.location,
			updated_at = NOW();
	`
	_, err := r.pool.Exec(ctx, batchUpsert, placeIDs, names, addresses, ratings, reviewCounts, priceLevels, lngs, lats)
	return err
}

var cityStateRegex = regexp.MustCompile(`,\s*([A-Za-z\s\.\-]+),\s*([A-Z]{2})\s+\d{5}`)

func ExtractCityStateFromAddress(address string) string {
	matches := cityStateRegex.FindStringSubmatch(address)
	if len(matches) >= 3 {
		city := strings.TrimSpace(matches[1])
		state := strings.TrimSpace(matches[2])
		if city != "" && state != "" {
			return fmt.Sprintf("%s, %s", city, state)
		}
	}
	return ""
}

func (r *PostgresRepository) GetNearestCityState(ctx context.Context, lat, lng float64) (string, error) {
	query := `
		SELECT address, ST_Distance(location, ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography) as dist_meters
		FROM restaurants
		WHERE address IS NOT NULL AND length(trim(address)) > 0
		ORDER BY location <-> ST_SetSRID(ST_MakePoint($1, $2), 4326)::geography
		LIMIT 1;
	`
	var address string
	var distMeters float64
	err := r.pool.QueryRow(ctx, query, lng, lat).Scan(&address, &distMeters)
	if err != nil {
		return "", err
	}
	if distMeters <= 35000 {
		cityState := ExtractCityStateFromAddress(address)
		if cityState != "" {
			return cityState, nil
		}
	}
	return "", nil
}



