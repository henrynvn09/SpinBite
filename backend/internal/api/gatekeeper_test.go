package api

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/henrynvn09/spinbite/backend/internal/config"
	"github.com/henrynvn09/spinbite/backend/internal/db"
)

const testPassphrase = "test-256-character-passphrase-0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

func setupTestServer() (*Server, *httptest.Server) {
	cfg := config.Config{
		Host:                  "127.0.0.1",
		Port:                  "8080",
		HenryAccessPassphrase: testPassphrase,
		HenrySessionSecret:    "test-session-secret-key-32-bytes",
		RateLimitRPM:          60,
		RateLimitBurst:        20,
		MaxRequestBodyBytes:   1 << 20,
	}

	repo := &db.MockRepository{}
	server := NewServer(cfg, repo)

	// Set a mock web handler
	mockWeb := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("<html><body>Mock Flutter Web Content</body></html>"))
	})
	server.Gatekeeper().SetWebHandler(mockWeb)

	ts := httptest.NewServer(server.Router())
	return server, ts
}

func TestGatekeeperUnauthenticatedServesUnlockScreen(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	client := &http.Client{}
	resp, err := client.Get(ts.URL + "/")
	if err != nil {
		t.Fatalf("failed to make request: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Errorf("expected status 200, got %d", resp.StatusCode)
	}

	buf := new(bytes.Buffer)
	_, _ = buf.ReadFrom(resp.Body)
	body := buf.String()

	if !strings.Contains(body, "Gatekeeper Access") || !strings.Contains(body, "Unlock Session") {
		t.Errorf("expected unlock screen HTML, got: %s", body)
	}
}

func TestGatekeeperValidAuthIssuesCookieAndSucceeds(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	payload, _ := json.Marshal(map[string]string{
		"passphrase": testPassphrase,
	})

	resp, err := http.Post(ts.URL+"/auth", "application/json", bytes.NewReader(payload))
	if err != nil {
		t.Fatalf("failed to post auth: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		t.Errorf("expected 200 OK, got %d", resp.StatusCode)
	}

	cookies := resp.Cookies()
	var sessionCookie *http.Cookie
	for _, c := range cookies {
		if c.Name == HenrySessionCookieName {
			sessionCookie = c
			break
		}
	}

	if sessionCookie == nil {
		t.Fatal("expected session cookie to be set, but none found")
	}

	if sessionCookie.MaxAge <= 0 || !sessionCookie.HttpOnly {
		t.Errorf("expected cookie to have positive MaxAge and HttpOnly, got %+v", sessionCookie)
	}

	// Now access the protected web app using this cookie
	req, _ := http.NewRequest(http.MethodGet, ts.URL+"/", nil)
	req.AddCookie(sessionCookie)

	client := &http.Client{}
	webResp, err := client.Do(req)
	if err != nil {
		t.Fatalf("failed to get with cookie: %v", err)
	}
	defer webResp.Body.Close()

	buf := new(bytes.Buffer)
	_, _ = buf.ReadFrom(webResp.Body)
	webBody := buf.String()

	if !strings.Contains(webBody, "Mock Flutter Web Content") {
		t.Errorf("expected web app content, got: %s", webBody)
	}
}

func TestGatekeeperInvalidAuthReturns401(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	payload, _ := json.Marshal(map[string]string{
		"passphrase": "wrong-invalid-passphrase",
	})

	resp, err := http.Post(ts.URL+"/auth", "application/json", bytes.NewReader(payload))
	if err != nil {
		t.Fatalf("failed to post auth: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusUnauthorized {
		t.Errorf("expected 401 Unauthorized, got %d", resp.StatusCode)
	}
}

func TestGatekeeperAuthRateLimiterLocksOutAfter5Attempts(t *testing.T) {
	server, _ := setupTestServer()
	limiter := server.Gatekeeper().authLimiter

	testIP := "198.51.100.42"

	// 4 failures should not lock out
	for i := 1; i <= 4; i++ {
		lockedOut, _ := limiter.RecordFailure(testIP)
		if lockedOut {
			t.Fatalf("did not expect lockout on failure %d", i)
		}
		allowed, _ := limiter.Allow(testIP)
		if !allowed {
			t.Fatalf("expected allowed true on failure %d", i)
		}
	}

	// 5th failure triggers lockout
	lockedOut, retryAfter := limiter.RecordFailure(testIP)
	if !lockedOut {
		t.Fatal("expected lockout on 5th failure")
	}
	if retryAfter <= 0 {
		t.Errorf("expected positive retryAfter, got %d", retryAfter)
	}

	// Immediate next attempt should be disallowed
	allowed, rem := limiter.Allow(testIP)
	if allowed {
		t.Fatal("expected allowed false after 5 failures")
	}
	if rem <= 0 {
		t.Errorf("expected remaining lockout time > 0, got %d", rem)
	}

	// Resetting clears the lock
	limiter.Reset(testIP)
	allowedAfterReset, _ := limiter.Allow(testIP)
	if !allowedAfterReset {
		t.Fatal("expected allowed true after reset")
	}
}

func TestGatekeeperMagicLinkRedirectsAndSetsCookie(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	client := &http.Client{
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			return http.ErrUseLastResponse // do not follow redirect
		},
	}

	magicURL := ts.URL + "/?key=" + testPassphrase
	resp, err := client.Get(magicURL)
	if err != nil {
		t.Fatalf("failed to make magic link request: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusSeeOther {
		t.Errorf("expected 303 SeeOther redirect, got %d", resp.StatusCode)
	}

	loc := resp.Header.Get("Location")
	if loc != "/" {
		t.Errorf("expected redirect to '/', got %s", loc)
	}

	var sessionCookie *http.Cookie
	for _, c := range resp.Cookies() {
		if c.Name == HenrySessionCookieName {
			sessionCookie = c
			break
		}
	}

	if sessionCookie == nil {
		t.Fatal("expected session cookie to be set on magic link request")
	}
}

func TestGatekeeperLogoutClearsCookie(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	client := &http.Client{
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}

	resp, err := client.Get(ts.URL + "/auth/logout")
	if err != nil {
		t.Fatalf("failed to call logout: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusSeeOther {
		t.Errorf("expected 303 SeeOther on logout, got %d", resp.StatusCode)
	}

	var sessionCookie *http.Cookie
	for _, c := range resp.Cookies() {
		if c.Name == HenrySessionCookieName {
			sessionCookie = c
			break
		}
	}

	if sessionCookie == nil || sessionCookie.MaxAge > 0 {
		t.Errorf("expected expired cookie on logout, got %+v", sessionCookie)
	}
}

func TestLegacyHenryPathRedirects(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	client := &http.Client{
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}

	resp, err := client.Get(ts.URL + "/henry")
	if err != nil {
		t.Fatalf("failed to get /henry: %v", err)
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusMovedPermanently {
		t.Errorf("expected 301 MovedPermanently, got %d", resp.StatusCode)
	}

	loc := resp.Header.Get("Location")
	if !strings.HasPrefix(loc, "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org") {
		t.Errorf("expected redirect to spinbite subdomain, got %s", loc)
	}

	// Test /spinbite redirect
	resp2, err := client.Get(ts.URL + "/spinbite")
	if err != nil {
		t.Fatalf("failed to get /spinbite: %v", err)
	}
	defer resp2.Body.Close()
	if resp2.StatusCode != http.StatusMovedPermanently {
		t.Errorf("expected 301 MovedPermanently, got %d", resp2.StatusCode)
	}
	loc2 := resp2.Header.Get("Location")
	if !strings.HasPrefix(loc2, "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org") {
		t.Errorf("expected redirect to spinbite subdomain, got %s", loc2)
	}

	// Test apex domain non-API root redirects to spinbite subdomain
	req, err := http.NewRequest(http.MethodGet, ts.URL+"/", nil)
	if err != nil {
		t.Fatalf("failed to create req: %v", err)
	}
	req.Host = "spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org"
	resp3, err := client.Do(req)
	if err != nil {
		t.Fatalf("failed to execute request: %v", err)
	}
	defer resp3.Body.Close()
	if resp3.StatusCode != http.StatusMovedPermanently {
		t.Errorf("expected 301 MovedPermanently, got %d", resp3.StatusCode)
	}
	loc3 := resp3.Header.Get("Location")
	if loc3 != "https://spinbite.spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org/" {
		t.Errorf("expected redirect to spinbite subdomain root, got %s", loc3)
	}

	// Test apex domain API /health endpoint is served directly, not redirected
	reqHealth, err := http.NewRequest(http.MethodGet, ts.URL+"/health", nil)
	if err != nil {
		t.Fatalf("failed to create req: %v", err)
	}
	reqHealth.Host = "spinbiteapikladsnqknfdfsighwehkwerwe.dpdns.org"
	respHealth, err := client.Do(reqHealth)
	if err != nil {
		t.Fatalf("failed to execute health request: %v", err)
	}
	defer respHealth.Body.Close()
	if respHealth.StatusCode != http.StatusOK {
		t.Errorf("expected 200 OK on /health with apex host, got %d", respHealth.StatusCode)
	}
}

func TestSessionTokenValidation_ClockSkewAndExpiration(t *testing.T) {
	server, _ := setupTestServer()
	gk := server.Gatekeeper()

	// Valid fresh cookie
	cookie := gk.MintSessionCookie(time.Now())
	if !gk.ValidateSessionToken(cookie.Value) {
		t.Fatal("expected fresh token to be valid")
	}

	// Future token beyond 5 minutes
	futureCookie := gk.MintSessionCookie(time.Now().Add(10 * time.Minute))
	if gk.ValidateSessionToken(futureCookie.Value) {
		t.Fatal("expected future token >5m to be invalid")
	}

	// Expired token (>365 days)
	expiredCookie := gk.MintSessionCookie(time.Now().Add(-366 * 24 * time.Hour))
	if gk.ValidateSessionToken(expiredCookie.Value) {
		t.Fatal("expected expired token >365d to be invalid")
	}

	// Tampered token
	tampered := cookie.Value + "extra"
	if gk.ValidateSessionToken(tampered) {
		t.Fatal("expected tampered token to be invalid")
	}
}

func TestGatekeeperPublicWebAssetsServedWithoutAuth(t *testing.T) {
	_, ts := setupTestServer()
	defer ts.Close()

	publicPaths := []string{
		"/manifest.json",
		"/favicon.png",
		"/favicon.ico",
		"/robots.txt",
		"/icons/Icon-192.png",
	}

	client := &http.Client{}
	for _, p := range publicPaths {
		resp, err := client.Get(ts.URL + p)
		if err != nil {
			t.Fatalf("failed to get %s: %v", p, err)
		}
		resp.Body.Close()

		if resp.StatusCode != http.StatusOK {
			t.Errorf("expected 200 OK for %s without auth, got %d", p, resp.StatusCode)
		}
	}
}

