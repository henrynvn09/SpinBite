package api

import (
	"crypto/hmac"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	HenrySessionCookieName = "spinbite_henry_session"
	HenrySessionDuration   = 365 * 24 * time.Hour
	MaxFailedAuthAttempts  = 5
	AuthLockoutDuration    = 15 * time.Minute
	AuthWindowDuration     = 1 * time.Minute
)

// authFailureRecord tracks failed attempts and lockouts for a single IP.
type authFailureRecord struct {
	failures     int
	firstFailure time.Time
	lockoutUntil time.Time
}

// AuthRateLimiter guards the passphrase verification endpoint against brute-force attacks.
type AuthRateLimiter struct {
	mu          sync.Mutex
	records     map[string]*authFailureRecord
	cleanupStop chan struct{}
}

// NewAuthRateLimiter creates an AuthRateLimiter and launches periodic cleanup.
func NewAuthRateLimiter() *AuthRateLimiter {
	limiter := &AuthRateLimiter{
		records:     make(map[string]*authFailureRecord),
		cleanupStop: make(chan struct{}),
	}
	go limiter.cleanupLoop()
	return limiter
}

// Stop terminates the background cleanup routine.
func (a *AuthRateLimiter) Stop() {
	close(a.cleanupStop)
}

func (a *AuthRateLimiter) cleanupLoop() {
	ticker := time.NewTicker(5 * time.Minute)
	defer ticker.Stop()
	for {
		select {
		case <-ticker.C:
			a.mu.Lock()
			now := time.Now()
			for ip, rec := range a.records {
				if now.After(rec.lockoutUntil) && now.Sub(rec.firstFailure) > AuthWindowDuration*2 {
					delete(a.records, ip)
				}
			}
			a.mu.Unlock()
		case <-a.cleanupStop:
			return
		}
	}
}

// Allow checks whether an IP is permitted to attempt authentication.
func (a *AuthRateLimiter) Allow(ip string) (bool, int) {
	a.mu.Lock()
	defer a.mu.Unlock()

	rec, exists := a.records[ip]
	if !exists {
		return true, 0
	}

	now := time.Now()
	if now.Before(rec.lockoutUntil) {
		remaining := int(rec.lockoutUntil.Sub(now).Seconds())
		if remaining <= 0 {
			remaining = 1
		}
		return false, remaining
	}

	return true, 0
}

// RecordFailure notes a failed authentication attempt.
func (a *AuthRateLimiter) RecordFailure(ip string) (bool, int) {
	a.mu.Lock()
	defer a.mu.Unlock()

	now := time.Now()
	rec, exists := a.records[ip]
	if !exists {
		rec = &authFailureRecord{
			failures:     1,
			firstFailure: now,
		}
		a.records[ip] = rec
		return false, 0
	}

	// Reset window if more than 1 minute passed since first failure and not locked out
	if now.After(rec.lockoutUntil) && now.Sub(rec.firstFailure) > AuthWindowDuration {
		rec.failures = 1
		rec.firstFailure = now
		rec.lockoutUntil = time.Time{}
		return false, 0
	}

	rec.failures++
	if rec.failures >= MaxFailedAuthAttempts {
		rec.lockoutUntil = now.Add(AuthLockoutDuration)
		return true, int(AuthLockoutDuration.Seconds())
	}

	return false, 0
}

// Reset clears failure tracking for an IP after a successful authentication.
func (a *AuthRateLimiter) Reset(ip string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	delete(a.records, ip)
}

// Gatekeeper verifies access passphrases, mints HMAC session cookies, and guards Flutter Web assets.
type Gatekeeper struct {
	passphraseHash [32]byte
	sessionSecret  []byte
	authLimiter    *AuthRateLimiter
	webHandler     http.Handler
	isConfigured   bool
}

type spaFileSystem struct {
	root http.FileSystem
}

func (fs spaFileSystem) Open(name string) (http.File, error) {
	f, err := fs.root.Open(name)
	if os.IsNotExist(err) {
		return fs.root.Open("index.html")
	}
	return f, err
}

// NewGatekeeper creates an initialized Gatekeeper instance.
func NewGatekeeper(passphrase, sessionSecret, webDistDir string) *Gatekeeper {
	var hash [32]byte
	isConfigured := passphrase != ""
	if isConfigured {
		hash = sha256.Sum256([]byte(passphrase))
	}

	secret := []byte(sessionSecret)
	if len(secret) == 0 {
		// Derive deterministic secret from passphrase hash
		derived := sha256.Sum256(append(hash[:], []byte("-spinbite-session-secret")...))
		secret = derived[:]
	}

	var webHandler http.Handler
	if webDistDir != "" {
		if stat, err := os.Stat(webDistDir); err == nil && stat.IsDir() {
			fileServer := http.FileServer(spaFileSystem{root: http.Dir(webDistDir)})
			webHandler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Cache-Control", "no-store, no-cache, must-revalidate, proxy-revalidate, max-age=0")
				w.Header().Set("Pragma", "no-cache")
				w.Header().Set("Expires", "0")
				w.Header().Set("CDN-Cache-Control", "no-store")
				w.Header().Set("Cloudflare-CDN-Cache-Control", "no-store")
				fileServer.ServeHTTP(w, r)
			})
		}
	}

	return &Gatekeeper{
		passphraseHash: hash,
		sessionSecret:  secret,
		authLimiter:    NewAuthRateLimiter(),
		webHandler:     webHandler,
		isConfigured:   isConfigured,
	}
}

// SetWebHandler allows injecting a mock or custom file handler for testing.
func (g *Gatekeeper) SetWebHandler(h http.Handler) {
	g.webHandler = h
}

// ValidateSessionToken verifies the timestamp and HMAC signature of a session cookie value.
func (g *Gatekeeper) ValidateSessionToken(token string) bool {
	parts := strings.SplitN(token, ".", 2)
	if len(parts) != 2 {
		return false
	}

	tsHex, signatureHex := parts[0], parts[1]
	sec, err := strconv.ParseInt(tsHex, 16, 64)
	if err != nil {
		return false
	}

	issuedAt := time.Unix(sec, 0)
	now := time.Now()

	// Token must be issued in the past and within the 1-year lifetime (with 5-minute future clock skew tolerance)
	if now.Sub(issuedAt) > HenrySessionDuration || issuedAt.Sub(now) > 5*time.Minute {
		return false
	}

	expectedSig := g.computeHMAC(tsHex)
	return subtle.ConstantTimeCompare([]byte(signatureHex), []byte(expectedSig)) == 1
}

func (g *Gatekeeper) computeHMAC(data string) string {
	mac := hmac.New(sha256.New, g.sessionSecret)
	mac.Write([]byte(data))
	return hex.EncodeToString(mac.Sum(nil))
}

// MintSessionCookie generates a signed 1-year session cookie.
func (g *Gatekeeper) MintSessionCookie(now time.Time) *http.Cookie {
	tsHex := fmt.Sprintf("%x", now.Unix())
	signature := g.computeHMAC(tsHex)
	value := tsHex + "." + signature

	return &http.Cookie{
		Name:     HenrySessionCookieName,
		Value:    value,
		Path:     "/",
		MaxAge:   int(HenrySessionDuration.Seconds()),
		HttpOnly: true,
		Secure:   true,
		SameSite: http.SameSiteLaxMode,
	}
}

// HandleAuth verifies a submitted passphrase, records failures, and sets a session cookie on success.
func (g *Gatekeeper) HandleAuth(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	clientIP := extractIP(r)
	allowed, retryAfter := g.authLimiter.Allow(clientIP)
	if !allowed {
		w.Header().Set("Retry-After", strconv.Itoa(retryAfter))
		writeError(w, http.StatusTooManyRequests, fmt.Sprintf("rate limit exceeded: locked out for %d seconds", retryAfter))
		return
	}

	var req struct {
		Passphrase string `json:"passphrase"`
	}

	contentType := r.Header.Get("Content-Type")
	if strings.Contains(contentType, "application/json") {
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeError(w, http.StatusBadRequest, "invalid json payload")
			return
		}
	} else {
		req.Passphrase = r.PostFormValue("passphrase")
	}

	req.Passphrase = strings.TrimSpace(req.Passphrase)
	if req.Passphrase == "" || !g.isConfigured {
		lockedOut, lockoutSec := g.authLimiter.RecordFailure(clientIP)
		if lockedOut {
			w.Header().Set("Retry-After", strconv.Itoa(lockoutSec))
			writeError(w, http.StatusTooManyRequests, "rate limit exceeded: temporarily locked out")
			return
		}
		writeError(w, http.StatusUnauthorized, "invalid access passphrase")
		return
	}

	inputHash := sha256.Sum256([]byte(req.Passphrase))
	if subtle.ConstantTimeCompare(inputHash[:], g.passphraseHash[:]) != 1 {
		lockedOut, lockoutSec := g.authLimiter.RecordFailure(clientIP)
		if lockedOut {
			w.Header().Set("Retry-After", strconv.Itoa(lockoutSec))
			writeError(w, http.StatusTooManyRequests, "rate limit exceeded: temporarily locked out")
			return
		}
		writeError(w, http.StatusUnauthorized, "invalid access passphrase")
		return
	}

	// Success: reset failures and issue cookie
	g.authLimiter.Reset(clientIP)
	cookie := g.MintSessionCookie(time.Now())
	http.SetCookie(w, cookie)

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(map[string]string{
		"status":  "ok",
		"message": "authenticated",
	})
}

// HandleLogout clears the session cookie and redirects to root.
func (g *Gatekeeper) HandleLogout(w http.ResponseWriter, r *http.Request) {
	cookie := &http.Cookie{
		Name:     HenrySessionCookieName,
		Value:    "",
		Path:     "/",
		MaxAge:   -1,
		Expires:  time.Unix(0, 0),
		HttpOnly: true,
		Secure:   true,
		SameSite: http.SameSiteLaxMode,
	}
	http.SetCookie(w, cookie)
	http.Redirect(w, r, "/", http.StatusSeeOther)
}

// Middleware enforces authentication. If authenticated, it forwards to next; otherwise serves the unlock screen.
func (g *Gatekeeper) Middleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		// Check for magic link onboarding parameter (?key=...)
		if key := r.URL.Query().Get("key"); key != "" && g.isConfigured {
			keyHash := sha256.Sum256([]byte(strings.TrimSpace(key)))
			if subtle.ConstantTimeCompare(keyHash[:], g.passphraseHash[:]) == 1 {
				g.authLimiter.Reset(extractIP(r))
				cookie := g.MintSessionCookie(time.Now())
				http.SetCookie(w, cookie)

				// Strip query parameter and redirect to clean path
				cleanURL := r.URL.Path
				if cleanURL == "" {
					cleanURL = "/"
				}
				http.Redirect(w, r, cleanURL, http.StatusSeeOther)
				return
			}
		}

		// Check for valid session cookie
		if cookie, err := r.Cookie(HenrySessionCookieName); err == nil && cookie.Value != "" {
			if g.ValidateSessionToken(cookie.Value) {
				next.ServeHTTP(w, r)
				return
			}
		}

		// Check for Bearer token authorization header as alternative API pathway
		authHeader := r.Header.Get("Authorization")
		if strings.HasPrefix(authHeader, "Bearer ") {
			token := strings.TrimPrefix(authHeader, "Bearer ")
			if g.ValidateSessionToken(token) {
				next.ServeHTTP(w, r)
				return
			}
			tokenHash := sha256.Sum256([]byte(strings.TrimSpace(token)))
			if subtle.ConstantTimeCompare(tokenHash[:], g.passphraseHash[:]) == 1 {
				next.ServeHTTP(w, r)
				return
			}
		}

		// Allow public web metadata (manifest, icons, favicon) to be served without authentication
		if isPublicWebAsset(r.URL.Path) && g.webHandler != nil {
			g.webHandler.ServeHTTP(w, r)
			return
		}

		// Unauthenticated request: if requesting JSON API, return 401
		accept := r.Header.Get("Accept")
		if strings.Contains(accept, "application/json") || strings.HasPrefix(r.URL.Path, "/api/") {
			writeError(w, http.StatusUnauthorized, "unauthorized: valid session required")
			return
		}

		// Serve lightweight Unlock HTML Screen
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store, no-cache, must-revalidate")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(UnlockScreenHTML))
	})
}

func isPublicWebAsset(path string) bool {
	return path == "/manifest.json" ||
		path == "/favicon.png" ||
		path == "/favicon.ico" ||
		path == "/robots.txt" ||
		path == "/apple-touch-icon.png" ||
		path == "/apple-touch-icon-precomposed.png" ||
		strings.HasSuffix(path, ".map") ||
		strings.HasPrefix(path, "/icons/")
}
