package api

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/go-chi/cors"
	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
	"github.com/henrynvn09/spinbite/backend/internal/models"
)

var defaultCuisines = []string{
	"Vietnamese",
	"Mexican",
	"Italian",
	"Japanese",
	"Thai",
	"American",
	"BBQ",
	"Indian",
	"Korean",
	"Mediterranean",
}

type Server struct {
	cfg  config.Config
	repo db.Repository
}

func NewServer(cfg config.Config, repo db.Repository) *Server {
	return &Server{cfg: cfg, repo: repo}
}

func (s *Server) Router() http.Handler {
	r := chi.NewRouter()

	r.Use(middleware.RequestID)
	r.Use(middleware.RealIP)
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)

	r.Use(cors.Handler(cors.Options{
		AllowedOrigins:   []string{"*"},
		AllowedMethods:   []string{"GET", "POST", "OPTIONS"},
		AllowedHeaders:   []string{"Accept", "Authorization", "Content-Type"},
		AllowCredentials: false,
		MaxAge:           300,
	}))

	r.Get("/health", s.handleHealth)
	r.Get("/api/v1/config", s.handleConfig)

	r.Route("/api/v1", func(r chi.Router) {
		r.Get("/cuisines", s.handleGetCuisines)
		r.Get("/restaurants", s.handleGetRestaurants)
		r.Get("/dishes", s.handleGetDishes)
		r.Get("/wheel/candidates", s.handleGetWheelCandidates)
	})

	return r
}

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	dbStatus := "healthy"
	if err := s.repo.Ping(r.Context()); err != nil {
		dbStatus = "unreachable: " + err.Error()
	}

	writeJSON(w, http.StatusOK, models.HealthResponse{
		Status:   "ok",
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
	cuisine := q.Get("cuisine")
	lat := parseFloat(q.Get("lat"), 32.7767)     // default DFW lat
	lng := parseFloat(q.Get("lng"), -96.7970)   // default DFW lng
	radius := parseFloat(q.Get("radius"), 15000) // default 15km
	limit := parseInt(q.Get("limit"), 20)

	rests, err := s.repo.GetRestaurants(r.Context(), cuisine, lat, lng, radius, limit)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	writeJSON(w, http.StatusOK, rests)
}

func (s *Server) handleGetDishes(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	cuisine := q.Get("cuisine")
	dietary := parseList(q.Get("dietary"))
	lat := parseFloat(q.Get("lat"), 32.7767)
	lng := parseFloat(q.Get("lng"), -96.7970)
	radius := parseFloat(q.Get("radius"), 15000)
	limit := parseInt(q.Get("limit"), 20)

	dishes, err := s.repo.GetDishes(r.Context(), cuisine, dietary, lat, lng, radius, limit)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	writeJSON(w, http.StatusOK, dishes)
}

func (s *Server) handleGetWheelCandidates(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	mode := q.Get("mode") // cuisine, dish, restaurant
	if mode == "" {
		mode = "restaurant"
	}
	cuisine := q.Get("cuisine")
	dietary := parseList(q.Get("dietary"))
	lat := parseFloat(q.Get("lat"), 32.7767)
	lng := parseFloat(q.Get("lng"), -96.7970)
	radius := parseFloat(q.Get("radius"), 15000)
	count := parseInt(q.Get("count"), 8)

	// Special case: if mode == cuisine, return cuisine wheel candidates
	if mode == "cuisine" {
		cuisines := defaultCuisines
		if s.cfg.FeatureFlags.CuisineMode == config.CuisineModeDatabase {
			if dbC, err := s.repo.GetCuisinesFromDB(r.Context()); err == nil && len(dbC) > 0 {
				cuisines = dbC
			}
		}
		var candidates []models.WheelCandidate
		for i, c := range cuisines {
			if i >= count {
				break
			}
			candidates = append(candidates, models.WheelCandidate{
				ID:       strconv.Itoa(i + 1),
				Title:    c,
				Subtitle: "Cuisine Option",
				Mode:     "cuisine",
				Rating:   4.8,
			})
		}
		writeJSON(w, http.StatusOK, candidates)
		return
	}

	candidates, err := s.repo.GetWheelCandidates(r.Context(), mode, cuisine, dietary, lat, lng, radius, count)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	writeJSON(w, http.StatusOK, candidates)
}

func writeJSON(w http.ResponseWriter, status int, data any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(data)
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
