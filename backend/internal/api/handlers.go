package api

import (
	"context"
	"encoding/json"
	"fmt"
	"math/rand"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/go-chi/cors"
	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/henrynvn09/spinbite/backend/internal/models"
)

var defaultCuisines = []string{
	"American",
	"BBQ",
	"Indian",
	"Italian",
	"Japanese",
	"Korean",
	"Mediterranean",
	"Mexican",
	"Thai",
	"Vietnamese",
}

type Server struct {
	cfg          config.Config
	repo         db.Repository
	googleClient GooglePlacesClient
	gatekeeper   *Gatekeeper
}

func NewServer(cfg config.Config, repo db.Repository) *Server {
	return &Server{
		cfg:          cfg,
		repo:         repo,
		googleClient: NewGooglePlacesClient(cfg.GooglePlacesAPIKey),
		gatekeeper:   NewGatekeeper(cfg.HenryAccessPassphrase, cfg.HenrySessionSecret, cfg.WebDistDir),
	}
}

func (s *Server) SetGoogleClient(client GooglePlacesClient) {
	s.googleClient = client
}

func (s *Server) SetGatekeeper(g *Gatekeeper) {
	s.gatekeeper = g
}

func (s *Server) Gatekeeper() *Gatekeeper {
	return s.gatekeeper
}

func (s *Server) Router() http.Handler {
	r := chi.NewRouter()

	r.Use(middleware.RequestID)
	r.Use(middleware.RealIP)
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(SecurityHeaders)
	r.Use(RequestSizeLimit(s.cfg.MaxRequestBodyBytes))

	rateLimiter := NewRateLimiter(s.cfg.RateLimitRPM, s.cfg.RateLimitBurst)
	r.Use(rateLimiter.Middleware())
	r.Use(middleware.Timeout(30 * time.Second))

	r.Use(cors.Handler(cors.Options{
		AllowedOrigins:   []string{"*"},
		AllowedMethods:   []string{"GET", "POST", "OPTIONS"},
		AllowedHeaders:   []string{"Accept", "Authorization", "Content-Type", "X-API-Key"},
		AllowCredentials: false,
		MaxAge:           300,
	}))

	r.Get("/health", s.handleHealth)
	r.Get("/api/v1/config", s.handleConfig)

	// Gatekeeper authentication endpoints
	r.Post("/auth", s.gatekeeper.HandleAuth)
	r.Get("/auth/logout", s.gatekeeper.HandleLogout)
	r.Post("/auth/logout", s.gatekeeper.HandleLogout)

	// Path redirects: /henry and /spinbite -> spinbite subdomain
	r.Get("/henry", func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org/", http.StatusMovedPermanently)
	})
	r.Get("/henry/*", func(w http.ResponseWriter, r *http.Request) {
		target := "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org" + strings.TrimPrefix(r.URL.Path, "/henry")
		http.Redirect(w, r, target, http.StatusMovedPermanently)
	})
	r.Get("/spinbite", func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org/", http.StatusMovedPermanently)
	})
	r.Get("/spinbite/*", func(w http.ResponseWriter, r *http.Request) {
		target := "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org" + strings.TrimPrefix(r.URL.Path, "/spinbite")
		http.Redirect(w, r, target, http.StatusMovedPermanently)
	})

	r.Route("/api/v1", func(r chi.Router) {
		r.Get("/cuisines", s.handleGetCuisines)
		r.Get("/restaurants", s.handleGetRestaurants)
		r.Get("/dishes", s.handleGetDishes)
		r.Get("/wheel/candidates", s.handleGetWheelCandidates)
		r.Get("/location/reverse", s.handleReverseGeocode)
		r.Post("/telemetry", s.handlePostTelemetry)

		r.Group(func(r chi.Router) {
			r.Use(RequireAdminKey(s.cfg.AdminAPIKey))
			r.Get("/telemetry", s.handleGetTelemetry)
			r.Get("/telemetry/{id}", s.handleGetTelemetryByID)
		})
	})

	// Web client delivery protected by Gatekeeper
	webHandler := s.gatekeeper.webHandler
	if webHandler == nil {
		webHandler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "text/plain; charset=utf-8")
			w.WriteHeader(http.StatusOK)
			_, _ = w.Write([]byte("SpinBite Web Client - Flutter web bundle not yet generated."))
		})
	}
	gatekeeperMiddleware := s.gatekeeper.Middleware(webHandler)

	r.Handle("/*", http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		host := r.Host
		if colonIdx := strings.Index(host, ":"); colonIdx != -1 {
			host = host[:colonIdx]
		}

		// When accessed on the main/apex domain or legacy subdomain, redirect web client requests to the spinbite subdomain
		if host == "spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org" || host == "henry.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org" {
			target := "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org" + r.URL.RequestURI()
			http.Redirect(w, r, target, http.StatusMovedPermanently)
			return
		}

		gatekeeperMiddleware.ServeHTTP(w, r)
	}))

	return r
}

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	dbStatus := "healthy"
	statusCode := http.StatusOK
	statusText := "ok"
	if err := s.repo.Ping(r.Context()); err != nil {
		dbStatus = "unreachable"
		statusCode = http.StatusServiceUnavailable
		statusText = "degraded"
	}

	writeJSON(w, statusCode, models.HealthResponse{
		Status:   statusText,
		Database: dbStatus,
		Version:  "1.0.0",
	})
}

func (s *Server) handleConfig(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, s.cfg.FeatureFlags)
}

func (s *Server) handleGetCuisines(w http.ResponseWriter, r *http.Request) {
	switch s.cfg.FeatureFlags.CuisineMode {
	case config.CuisineModeDisabled:
		writeJSON(w, http.StatusOK, models.CuisineResponse{
			Cuisines: []string{},
			Source:   "disabled",
		})
		return
	case config.CuisineModeDatabase:
		dbCuisines, err := s.repo.GetCuisinesFromDB(r.Context())
		if err == nil && len(dbCuisines) > 0 {
			writeJSON(w, http.StatusOK, models.CuisineResponse{
				Cuisines: dbCuisines,
				Source:   "database",
			})
			return
		}
		// Fallback to hardcoded if DB returned 0 rows
		fallthrough
	default:
		writeJSON(w, http.StatusOK, models.CuisineResponse{
			Cuisines: defaultCuisines,
			Source:   "hardcoded",
		})
	}
}

func (s *Server) handleGetRestaurants(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	cuisine := sanitizeQueryParam(q.Get("cuisine"), 100)
	dietary := parseList(q.Get("dietary"))
	lat, lng, radius := parseGeoParams(q)
	limit := parseInt(q.Get("limit"), models.DefaultResultLimit)
	if limit < 1 {
		limit = 1
	} else if limit > 100 {
		limit = 100
	}

	dish := sanitizeQueryParam(q.Get("dish"), 100)

	rests, err := s.repo.GetRestaurants(r.Context(), cuisine, dietary, lat, lng, radius, limit, dish)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
		return
	}
	writeJSON(w, http.StatusOK, rests)
}

func (s *Server) handleGetDishes(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	cuisine := sanitizeQueryParam(q.Get("cuisine"), 100)
	dietary := parseList(q.Get("dietary"))
	lat, lng, radius := parseGeoParams(q)
	limit := parseInt(q.Get("limit"), models.DefaultResultLimit)
	if limit < 1 {
		limit = 1
	} else if limit > 100 {
		limit = 100
	}

	dishes, err := s.repo.GetDishes(r.Context(), cuisine, dietary, lat, lng, radius, limit)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
		return
	}
	writeJSON(w, http.StatusOK, dishes)
}

func (s *Server) handleGetWheelCandidates(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	provider := strings.ToLower(strings.TrimSpace(q.Get("provider")))
	minRating := parseFloat(q.Get("min_rating"), 0.0)
	minReviews := parseInt(q.Get("min_reviews"), 0)

	mode := q.Get("mode")
	switch models.SpinMode(mode) {
	case models.SpinModeCuisine, models.SpinModeDish, models.SpinModeRestaurant:
		// valid
	default:
		mode = string(models.SpinModeRestaurant)
	}
	cuisine := sanitizeQueryParam(q.Get("cuisine"), 100)
	dish := sanitizeQueryParam(q.Get("dish"), 100)
	dietary := parseList(q.Get("dietary"))
	lat, lng, radius := parseGeoParams(q)
	count := parseInt(q.Get("count"), models.DefaultCandidateCount)
	if count < 2 {
		count = 2
	} else if count > 100 {
		count = 100
	}

	// 1. Direct Google Places Mode
	if provider == "google" {
		candidates, cacheStatus, err := s.fetchGooglePlacesWithCache(r.Context(), lat, lng, radius, minRating, minReviews, count)
		if err != nil || len(candidates) == 0 {
			// Fallback gracefully to database restaurants when Google Places is unconfigured, errors, or returns zero candidates
			dbCandidates, dbErr := s.repo.GetWheelCandidates(r.Context(), string(models.SpinModeRestaurant), cuisine, dietary, lat, lng, radius, count, dish)
			if dbErr == nil && len(dbCandidates) > 0 {
				w.Header().Set("X-Data-Source", "database-fallback")
				w.Header().Set("X-Cache", "MISS")
				if err != nil {
					w.Header().Set("X-Fallback-Reason", err.Error())
				}
				writeJSON(w, http.StatusOK, dbCandidates)
				return
			}
			if err != nil {
				writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
				return
			}
		}
		w.Header().Set("X-Data-Source", "google")
		w.Header().Set("X-Cache", cacheStatus)
		writeJSON(w, http.StatusOK, candidates)
		return
	}

	// 2. Special case: if mode == cuisine, return cuisine wheel candidates
	if mode == string(models.SpinModeCuisine) {
		if s.cfg.FeatureFlags.CuisineMode == config.CuisineModeDisabled {
			mode = string(models.SpinModeRestaurant)
		} else {
			cuisines := defaultCuisines
			if s.cfg.FeatureFlags.CuisineMode == config.CuisineModeDatabase {
				if dbC, err := s.repo.GetCuisinesFromDB(r.Context()); err == nil && len(dbC) > 0 {
					cuisines = dbC
				}
			}
			// Shuffle cuisines to prevent deterministic alphabetical bias
			shuffled := make([]string, len(cuisines))
			copy(shuffled, cuisines)
			rand.Shuffle(len(shuffled), func(i, j int) {
				shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
			})

			candidates := []models.WheelCandidate{}
			for i, c := range shuffled {
				if i >= count {
					break
				}
				cuisineID := "cuisine_" + strings.ToLower(strings.ReplaceAll(c, " ", "_"))
				candidates = append(candidates, models.WheelCandidate{
					ID:       cuisineID,
					Title:    c,
					Subtitle: "Cuisine Option",
					Mode:     string(models.SpinModeCuisine),
					Rating:   4.8,
				})
			}
			w.Header().Set("X-Data-Source", "database")
			writeJSON(w, http.StatusOK, candidates)
			return
		}
	}

	// 3. Database query
	candidates, err := s.repo.GetWheelCandidates(r.Context(), mode, cuisine, dietary, lat, lng, radius, count, dish)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
		return
	}

	// 4. Auto-fallback check: if 0 candidates returned and local DB has 0 restaurants within 40 miles
	if len(candidates) == 0 {
		widerRestaurants, wErr := s.repo.GetRestaurants(r.Context(), "", nil, lat, lng, 64374, 1, "")
		if wErr == nil && len(widerRestaurants) == 0 {
			// Outside local coverage (>40 miles from crawled venues): auto-switch to Google Places
			googleCandidates, cacheStatus, gErr := s.fetchGooglePlacesWithCache(r.Context(), lat, lng, radius, minRating, minReviews, count)
			if gErr == nil {
				w.Header().Set("X-Data-Source", "google")
				w.Header().Set("X-Is-Fallback", "true")
				w.Header().Set("X-Cache", cacheStatus)
				writeJSON(w, http.StatusOK, googleCandidates)
				return
			}
		}
	}

	w.Header().Set("X-Data-Source", "database")
	writeJSON(w, http.StatusOK, candidates)
}

func (s *Server) fetchGooglePlacesWithCache(ctx context.Context, lat, lng, radius float64, minRating float64, minReviews int, count int) ([]models.WheelCandidate, string, error) {
	// 1. Check database cache first (must be covered AND have at least 1 candidate)
	cached, isCovered, err := s.repo.GetCachedGooglePlaces(ctx, lat, lng, radius, minRating, minReviews, count)
	if err == nil && isCovered && len(cached) > 0 {
		return cached, "HIT", nil
	}

	// 2. Cache MISS: query Google Places API for immediate candidates (up to 20 on page 1)
	fetchCount := count * 2
	if fetchCount < 20 {
		fetchCount = 20
	}
	candidates, err := s.googleClient.SearchNearbyRestaurants(ctx, lat, lng, radius, minRating, minReviews, fetchCount)
	if err != nil {
		if len(cached) > 0 {
			return cached, "HIT_FALLBACK", nil
		}
		return nil, "MISS", err
	}

	// 3. Asynchronously persist scan and all retrieved venues to PostgreSQL
	candidatesToSave := make([]models.WheelCandidate, len(candidates))
	copy(candidatesToSave, candidates)
	go func() {
		saveCtx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
		defer cancel()
		_ = s.repo.SaveGooglePlacesScan(saveCtx, lat, lng, radius, candidatesToSave)
	}()

	// 4. Randomize candidates so each spin serves non-deterministic slice
	shuffled := make([]models.WheelCandidate, len(candidates))
	copy(shuffled, candidates)
	rand.Shuffle(len(shuffled), func(i, j int) {
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	})

	if count > 0 && len(shuffled) > count {
		return shuffled[:count], "MISS", nil
	}

	return shuffled, "MISS", nil
}

func (s *Server) handleReverseGeocode(w http.ResponseWriter, r *http.Request) {
	latStr := r.URL.Query().Get("lat")
	lngStr := r.URL.Query().Get("lng")
	if latStr == "" || lngStr == "" {
		writeError(w, http.StatusBadRequest, "lat and lng query parameters are required")
		return
	}

	lat, err := strconv.ParseFloat(latStr, 64)
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid lat parameter")
		return
	}
	lng, err := strconv.ParseFloat(lngStr, 64)
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid lng parameter")
		return
	}

	cityState, err := s.repo.GetNearestCityState(r.Context(), lat, lng)
	if err == nil && cityState != "" {
		parts := strings.Split(cityState, ", ")
		city := parts[0]
		state := ""
		if len(parts) > 1 {
			state = parts[1]
		}
		writeJSON(w, http.StatusOK, models.LocationReverseResponse{
			DisplayName: cityState,
			City:        city,
			State:       state,
		})
		return
	}

	// Fallback to OpenStreetMap Nominatim with a short timeout
	client := &http.Client{Timeout: 3 * time.Second}
	reqURL := fmt.Sprintf("https://nominatim.openstreetmap.org/reverse?format=json&lat=%f&lon=%f", lat, lng)
	req, reqErr := http.NewRequestWithContext(r.Context(), http.MethodGet, reqURL, nil)
	if reqErr == nil {
		req.Header.Set("User-Agent", "SpinBite/1.0")
		resp, respErr := client.Do(req)
		if respErr == nil && resp.StatusCode == http.StatusOK {
			defer resp.Body.Close()
			var nomResp struct {
				Address struct {
					City        string `json:"city"`
					Town        string `json:"town"`
					Village     string `json:"village"`
					Suburb      string `json:"suburb"`
					State       string `json:"state"`
					CountryCode string `json:"country_code"`
					ISO         string `json:"ISO3166-2-lvl4"`
				} `json:"address"`
			}
			if err := json.NewDecoder(resp.Body).Decode(&nomResp); err == nil {
				city := nomResp.Address.City
				if city == "" {
					city = nomResp.Address.Town
				}
				if city == "" {
					city = nomResp.Address.Suburb
				}
				if city == "" {
					city = nomResp.Address.Village
				}
				state := nomResp.Address.State
				if strings.HasPrefix(nomResp.Address.ISO, "US-") {
					state = strings.TrimPrefix(nomResp.Address.ISO, "US-")
				}
				if city != "" && state != "" {
					display := fmt.Sprintf("%s, %s", city, state)
					writeJSON(w, http.StatusOK, models.LocationReverseResponse{
						DisplayName: display,
						City:        city,
						State:       state,
					})
					return
				}
			}
		}
	}

	writeJSON(w, http.StatusOK, models.LocationReverseResponse{
		DisplayName: "",
	})
}

func writeJSON(w http.ResponseWriter, status int, data any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(data)
}

func writeError(w http.ResponseWriter, status int, message string) {
	writeJSON(w, status, models.ErrorResponse{Error: message})
}

func parseGeoParams(q url.Values) (lat, lng, radius float64) {
	lat = parseFloat(q.Get("lat"), models.DefaultLatitude)
	if lat < -90 || lat > 90 {
		lat = models.DefaultLatitude
	}
	lng = parseFloat(q.Get("lng"), models.DefaultLongitude)
	if lng < -180 || lng > 180 {
		lng = models.DefaultLongitude
	}
	radius = parseFloat(q.Get("radius"), models.DefaultRadiusMeters)
	if radius < 100 {
		radius = 100
	} else if radius > 64374 {
		radius = 64374
	}
	return lat, lng, radius
}

func parseFloat(val string, def float64) float64 {
	if v, err := strconv.ParseFloat(val, 64); err == nil {
		return v
	}
	return def
}

func parseInt(val string, def int) int {
	if v, err := strconv.Atoi(val); err == nil {
		return v
	}
	return def
}

func parseList(val string) []string {
	if val == "" {
		return nil
	}
	parts := strings.Split(val, ",")
	var result []string
	for _, p := range parts {
		if trimmed := strings.TrimSpace(p); trimmed != "" {
			result = append(result, trimmed)
		}
	}
	return result
}

func sanitizeQueryParam(val string, maxLen int) string {
	trimmed := strings.TrimSpace(val)
	if len(trimmed) > maxLen {
		trimmed = trimmed[:maxLen]
	}
	return trimmed
}

func (s *Server) handlePostTelemetry(w http.ResponseWriter, r *http.Request) {
	var req models.TelemetryReport
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSON(w, http.StatusBadRequest, models.ErrorResponse{Error: "Invalid JSON telemetry payload"})
		return
	}

	if req.ID == "" {
		req.ID = fmt.Sprintf("rpt_%d", time.Now().UnixNano())
	}
	if req.ReceivedAt == "" {
		req.ReceivedAt = time.Now().UTC().Format(time.RFC3339)
	}
	if req.Logs == nil {
		req.Logs = []models.LogEntry{}
	}
	req.LogCount = len(req.Logs)

	if err := s.repo.StoreTelemetry(r.Context(), req); err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: "Failed to store telemetry: " + err.Error()})
		return
	}

	writeJSON(w, http.StatusCreated, models.TelemetryResponse{
		Status:        "received",
		ReportID:      req.ID,
		EntriesStored: req.LogCount,
		ReceivedAt:    req.ReceivedAt,
	})
}

func (s *Server) handleGetTelemetry(w http.ResponseWriter, r *http.Request) {
	limit := parseInt(r.URL.Query().Get("limit"), 20)
	if limit < 1 {
		limit = 1
	} else if limit > 100 {
		limit = 100
	}

	reports, err := s.repo.GetTelemetry(r.Context(), limit)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
		return
	}
	if reports == nil {
		reports = []models.TelemetryReport{}
	}

	writeJSON(w, http.StatusOK, models.TelemetryListResponse{
		Total:   len(reports),
		Reports: reports,
	})
}

func (s *Server) handleGetTelemetryByID(w http.ResponseWriter, r *http.Request) {
	id := chi.URLParam(r, "id")
	if id == "" {
		writeJSON(w, http.StatusBadRequest, models.ErrorResponse{Error: "Missing telemetry ID"})
		return
	}

	report, err := s.repo.GetTelemetryByID(r.Context(), id)
	if err != nil {
		writeJSON(w, http.StatusInternalServerError, models.ErrorResponse{Error: err.Error()})
		return
	}
	if report == nil {
		writeJSON(w, http.StatusNotFound, models.ErrorResponse{Error: "Telemetry report not found"})
		return
	}

	writeJSON(w, http.StatusOK, report)
}


