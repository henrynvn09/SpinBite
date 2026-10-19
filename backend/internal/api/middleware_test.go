package api

import (
	"bytes"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"
	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
)

func TestSecurityHeadersMiddleware(t *testing.T) {
	handler := SecurityHeaders(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	rec := httptest.NewRecorder()
	req := httptest.NewRequest("GET", "/health", nil)
	handler.ServeHTTP(rec, req)

	expectedHeaders := map[string]string{
		"X-Content-Type-Options":    "nosniff",
		"X-Frame-Options":           "DENY",
		"X-XSS-Protection":          "1; mode=block",
		"Strict-Transport-Security": "max-age=31536000; includeSubDomains",
		"Referrer-Policy":           "strict-origin-when-cross-origin",
		"Content-Security-Policy":   "default-src 'none'; frame-ancestors 'none'",
	}

	for header, expectedVal := range expectedHeaders {
		got := rec.Header().Get(header)
		if got != expectedVal {
			t.Errorf("header %s: expected %q, got %q", header, expectedVal, got)
		}
	}
}

func TestSecurityHeadersMiddleware_WebClientCSP(t *testing.T) {
	handler := SecurityHeaders(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	rec := httptest.NewRecorder()
	req := httptest.NewRequest("GET", "/flutter_bootstrap.js", nil)
	handler.ServeHTTP(rec, req)

	csp := rec.Header().Get("Content-Security-Policy")
	if !strings.Contains(csp, "https://www.gstatic.com") {
		t.Errorf("expected www.gstatic.com in web CSP, got %q", csp)
	}
	if !strings.Contains(csp, "worker-src 'self' blob:") {
		t.Errorf("expected worker-src in web CSP, got %q", csp)
	}
}

func TestRateLimiterMiddleware(t *testing.T) {
	// Limiter with 2 burst and 0 refill for deterministic testing
	rl := NewRateLimiter(0, 2)
	defer rl.Stop()

	handler := rl.Middleware()(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	// Request 1: allowed
	rec1 := httptest.NewRecorder()
	req1 := httptest.NewRequest("GET", "/test", nil)
	req1.RemoteAddr = "192.168.1.100:1234"
	handler.ServeHTTP(rec1, req1)
	if rec1.Code != http.StatusOK {
		t.Fatalf("request 1: expected 200, got %d", rec1.Code)
	}

	// Request 2: allowed
	rec2 := httptest.NewRecorder()
	req2 := httptest.NewRequest("GET", "/test", nil)
	req2.RemoteAddr = "192.168.1.100:1234"
	handler.ServeHTTP(rec2, req2)
	if rec2.Code != http.StatusOK {
		t.Fatalf("request 2: expected 200, got %d", rec2.Code)
	}

	// Request 3: blocked (burst exhausted)
	rec3 := httptest.NewRecorder()
	req3 := httptest.NewRequest("GET", "/test", nil)
	req3.RemoteAddr = "192.168.1.100:1234"
	handler.ServeHTTP(rec3, req3)
	if rec3.Code != http.StatusTooManyRequests {
		t.Fatalf("request 3: expected 429, got %d", rec3.Code)
	}
	if rec3.Header().Get("Retry-After") != "60" {
		t.Errorf("expected Retry-After 60, got %s", rec3.Header().Get("Retry-After"))
	}

	// Different IP: still allowed
	recOther := httptest.NewRecorder()
	reqOther := httptest.NewRequest("GET", "/test", nil)
	reqOther.RemoteAddr = "192.168.1.101:1234"
	handler.ServeHTTP(recOther, reqOther)
	if recOther.Code != http.StatusOK {
		t.Fatalf("different IP request: expected 200, got %d", recOther.Code)
	}
}

func TestRequireAdminKeyMiddleware(t *testing.T) {
	key := "secret-super-key"
	handler := RequireAdminKey(key)(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))

	// 1. Missing header -> 401
	recNoAuth := httptest.NewRecorder()
	reqNoAuth := httptest.NewRequest("GET", "/admin", nil)
	handler.ServeHTTP(recNoAuth, reqNoAuth)
	if recNoAuth.Code != http.StatusUnauthorized {
		t.Errorf("expected 401 unauthorized, got %d", recNoAuth.Code)
	}

	// 2. Wrong key -> 401
	recWrong := httptest.NewRecorder()
	reqWrong := httptest.NewRequest("GET", "/admin", nil)
	reqWrong.Header.Set("X-API-Key", "wrong-key")
	handler.ServeHTTP(recWrong, reqWrong)
	if recWrong.Code != http.StatusUnauthorized {
		t.Errorf("expected 401 unauthorized on wrong key, got %d", recWrong.Code)
	}

	// 3. Valid X-API-Key header -> 200
	recValidKey := httptest.NewRecorder()
	reqValidKey := httptest.NewRequest("GET", "/admin", nil)
	reqValidKey.Header.Set("X-API-Key", key)
	handler.ServeHTTP(recValidKey, reqValidKey)
	if recValidKey.Code != http.StatusOK {
		t.Errorf("expected 200 on valid X-API-Key, got %d", recValidKey.Code)
	}

	// 4. Valid Authorization Bearer token -> 200
	recValidBearer := httptest.NewRecorder()
	reqValidBearer := httptest.NewRequest("GET", "/admin", nil)
	reqValidBearer.Header.Set("Authorization", "Bearer "+key)
	handler.ServeHTTP(recValidBearer, reqValidBearer)
	if recValidBearer.Code != http.StatusOK {
		t.Errorf("expected 200 on valid Bearer token, got %d", recValidBearer.Code)
	}

	// 5. Unconfigured key (empty) -> 401 unauthorized
	emptyHandler := RequireAdminKey("")(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
	}))
	recEmpty := httptest.NewRecorder()
	reqEmpty := httptest.NewRequest("GET", "/admin", nil)
	emptyHandler.ServeHTTP(recEmpty, reqEmpty)
	if recEmpty.Code != http.StatusUnauthorized {
		t.Errorf("expected 401 when admin key is unconfigured, got %d", recEmpty.Code)
	}
}

func TestRequestSizeLimitMiddleware(t *testing.T) {
	limit := int64(64)
	handler := RequestSizeLimit(limit)(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, err := io.ReadAll(r.Body)
		if err != nil {
			http.Error(w, err.Error(), http.StatusRequestEntityTooLarge)
			return
		}
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(body)
	}))

	// Payload within limit
	smallBody := bytes.Repeat([]byte("a"), 32)
	recSmall := httptest.NewRecorder()
	reqSmall := httptest.NewRequest("POST", "/test", bytes.NewReader(smallBody))
	handler.ServeHTTP(recSmall, reqSmall)
	if recSmall.Code != http.StatusOK {
		t.Errorf("small payload: expected 200, got %d", recSmall.Code)
	}

	// Payload exceeding limit
	bigBody := bytes.Repeat([]byte("a"), 128)
	recBig := httptest.NewRecorder()
	reqBig := httptest.NewRequest("POST", "/test", bytes.NewReader(bigBody))
	handler.ServeHTTP(recBig, reqBig)
	if recBig.Code != http.StatusRequestEntityTooLarge {
		t.Errorf("big payload: expected 413, got %d", recBig.Code)
	}
}

func TestRouterTelemetryAuthIntegration(t *testing.T) {
	cfg := config.LoadConfig()
	cfg.AdminAPIKey = "test-admin-secret"
	repo := &db.MockRepository{}

	server := NewServer(cfg, repo)
	router := server.Router()

	// 1. Unauthenticated GET /api/v1/telemetry should return 401
	recUnauth := httptest.NewRecorder()
	reqUnauth := httptest.NewRequest("GET", "/api/v1/telemetry", nil)
	router.ServeHTTP(recUnauth, reqUnauth)
	if recUnauth.Code != http.StatusUnauthorized {
		t.Errorf("expected 401 for unauthenticated telemetry retrieval, got %d", recUnauth.Code)
	}

	// 2. Authenticated GET /api/v1/telemetry should return 200
	recAuth := httptest.NewRecorder()
	reqAuth := httptest.NewRequest("GET", "/api/v1/telemetry", nil)
	reqAuth.Header.Set("X-API-Key", "test-admin-secret")
	router.ServeHTTP(recAuth, reqAuth)
	if recAuth.Code != http.StatusOK {
		t.Errorf("expected 200 for authenticated telemetry retrieval, got %d", recAuth.Code)
	}

	// 3. Health check should remain public 200 without auth
	recHealth := httptest.NewRecorder()
	reqHealth := httptest.NewRequest("GET", "/health", nil)
	router.ServeHTTP(recHealth, reqHealth)
	if recHealth.Code != http.StatusOK {
		t.Errorf("expected 200 for public health check, got %d", recHealth.Code)
	}
}

func init() {
	_ = chi.NewRouter
}
