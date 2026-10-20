package api

import (
	"crypto/subtle"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"
)

// SecurityHeaders adds industry-standard hardening headers to all responses.
func SecurityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("X-Frame-Options", "DENY")
		w.Header().Set("X-XSS-Protection", "1; mode=block")
		w.Header().Set("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
		w.Header().Set("Referrer-Policy", "strict-origin-when-cross-origin")

		if strings.HasPrefix(r.URL.Path, "/api/") || r.URL.Path == "/health" {
			w.Header().Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
		} else {
			// Web client paths allow Flutter Web engine (CanvasKit), scripts, styles, fonts, and Cloudflare analytics
			w.Header().Set("Content-Security-Policy", "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval' https://www.gstatic.com https://static.cloudflareinsights.com; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' data: https://fonts.gstatic.com https://www.gstatic.com; img-src 'self' data: https: blob:; connect-src 'self' https: wss: data: blob:; worker-src 'self' blob:; frame-ancestors 'none'")
		}
		next.ServeHTTP(w, r)
	})
}

// RequestSizeLimit enforces a maximum body read limit to prevent payload flooding.
func RequestSizeLimit(maxBytes int64) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.Body != nil && maxBytes > 0 {
				r.Body = http.MaxBytesReader(w, r.Body, maxBytes)
			}
			next.ServeHTTP(w, r)
		})
	}
}

// tokenBucket tracks request tokens for an IP address.
type tokenBucket struct {
	tokens     float64
	lastUpdate time.Time
}

// RateLimiter implements a thread-safe token bucket rate limiter per client IP.
type RateLimiter struct {
	rpm         int
	burst       int
	mu          sync.Mutex
	buckets     map[string]*tokenBucket
	cleanupStop chan struct{}
}

// NewRateLimiter creates a RateLimiter and runs background cleanup.
func NewRateLimiter(rpm, burst int) *RateLimiter {
	rl := &RateLimiter{
		rpm:         rpm,
		burst:       burst,
		buckets:     make(map[string]*tokenBucket),
		cleanupStop: make(chan struct{}),
	}
	go rl.cleanupLoop()
	return rl
}

func (rl *RateLimiter) Stop() {
	close(rl.cleanupStop)
}

func (rl *RateLimiter) cleanupLoop() {
	ticker := time.NewTicker(5 * time.Minute)
	defer ticker.Stop()
	for {
		select {
		case <-ticker.C:
			rl.mu.Lock()
			now := time.Now()
			for ip, b := range rl.buckets {
				if now.Sub(b.lastUpdate) > 10*time.Minute {
					delete(rl.buckets, ip)
				}
			}
			rl.mu.Unlock()
		case <-rl.cleanupStop:
			return
		}
	}
}

// Allow checks if the given IP address is allowed to proceed.
func (rl *RateLimiter) Allow(ip string) bool {
	if rl.rpm <= 0 && rl.burst <= 0 {
		return true
	}

	rl.mu.Lock()
	defer rl.mu.Unlock()

	now := time.Now()
	b, exists := rl.buckets[ip]
	if !exists {
		tokens := float64(rl.burst) - 1.0
		rl.buckets[ip] = &tokenBucket{
			tokens:     tokens,
			lastUpdate: now,
		}
		return tokens >= 0
	}

	elapsed := now.Sub(b.lastUpdate).Seconds()
	fillRate := float64(rl.rpm) / 60.0
	b.tokens += elapsed * fillRate
	if b.tokens > float64(rl.burst) {
		b.tokens = float64(rl.burst)
	}
	b.lastUpdate = now

	if b.tokens >= 1.0 {
		b.tokens -= 1.0
		return true
	}

	return false
}

// Middleware returns a chi/http middleware function enforcing the rate limit.
func (rl *RateLimiter) Middleware() func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			// Do not rate limit static web client assets (scripts, styles, images, fonts, wasm)
			if isStaticAssetRequest(r.URL.Path) {
				next.ServeHTTP(w, r)
				return
			}
			clientIP := extractIP(r)
			if !rl.Allow(clientIP) {
				w.Header().Set("Retry-After", "60")
				writeError(w, http.StatusTooManyRequests, "rate limit exceeded")
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}

func isStaticAssetRequest(path string) bool {
	if strings.HasPrefix(path, "/api/") {
		return false
	}
	ext := ""
	if idx := strings.LastIndex(path, "."); idx != -1 {
		ext = strings.ToLower(path[idx:])
	}
	switch ext {
	case ".js", ".mjs", ".wasm", ".css", ".png", ".jpg", ".jpeg", ".gif", ".svg", ".ico", ".ttf", ".otf", ".woff", ".woff2", ".map", ".html":
		return true
	}
	return strings.HasPrefix(path, "/assets/") ||
		strings.HasPrefix(path, "/canvaskit/") ||
		strings.HasPrefix(path, "/icons/") ||
		path == "/manifest.json" ||
		path == "/version.json" ||
		path == "/favicon.ico" ||
		path == "/favicon.png" ||
		path == "/robots.txt"
}

func extractIP(r *http.Request) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err == nil {
		return host
	}
	return r.RemoteAddr
}

// RequireAdminKey middleware validates an API key when AdminAPIKey is configured.
func RequireAdminKey(configuredKey string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if configuredKey == "" {
				writeError(w, http.StatusUnauthorized, "admin api key not configured")
				return
			}

			key := r.Header.Get("X-API-Key")
			if key == "" {
				auth := r.Header.Get("Authorization")
				if strings.HasPrefix(auth, "Bearer ") {
					key = strings.TrimPrefix(auth, "Bearer ")
				}
			}

			if key == "" || subtle.ConstantTimeCompare([]byte(key), []byte(configuredKey)) != 1 {
				writeError(w, http.StatusUnauthorized, "unauthorized")
				return
			}

			next.ServeHTTP(w, r)
		})
	}
}

