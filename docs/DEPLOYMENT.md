# SpinBite Deployment Guide: Cloudflare Tunnel & Docker Setup

This document is the definitive operational guide for deploying, managing, and migrating the SpinBite production stack across computers and domains.

---

## 1. System Architecture

SpinBite uses a zero-exposure ingress topology. No router port forwarding or public static IP addresses are required.

```
                              [Mobile / Web Client]
                                        │
                                        ▼ HTTPS (TLS 1.3 / Port 443)
                       ┌─────────────────────────────────┐
                       │   Cloudflare Anycast Network    │
                       │  - Free Auto-Renewing TLS Cert  │
                       │  - DDoS Protection & WAF        │
                       │  - DNS Routing & Ingress Rules  │
                       └────────────────┬────────────────┘
                                        │
                                        ▼ Encrypted Outbound QUIC Tunnel
┌───────────────────────────────────────┼────────────────────────────────────────┐
│ Local Host Machine (macOS / Linux)    │                                        │
│                                       ▼                                        │
│                       cloudflared background daemon                            │
│                                       │                                        │
│                                       ▼ HTTP over Local Loopback (127.0.0.1)   │
│                       ┌───────────────────────────────┐                        │
│                       │   SpinBite Go Backend (8080)  │                        │
│                       │   (Docker container)          │                        │
│                       └───────────────┬───────────────┘                        │
│                                       │                                        │
│                                       ▼ Docker Internal Bridge Network         │
│                       ┌───────────────────────────────┐                        │
│                       │   PostgreSQL + PostGIS (5432) │                        │
│                       │   (crawl_menu_db container)   │                        │
│                       └───────────────────────────────┘                        │
└────────────────────────────────────────────────────────────────────────────────┘
```

### Domain & Routing Separation

| Domain / Host | Route Target | Purpose |
| :--- | :--- | :--- |
| **`https://yourdomain.org`** (Apex) | Go REST API (`/health`, `/api/v1/*`) | Consumed by Android/iOS apps and web client. Non-API `/` redirects (HTTP 301) to web app. |
| **`https://spinbite.yourdomain.org`** | Gatekeeper + Flutter Web | Hosted web application protected by 256-character passphrase and HMAC session cookie. |
| **`https://henry.yourdomain.org`** | HTTP 301 Redirect | Legacy alias automatically redirecting to `spinbite.yourdomain.org`. |

---

## 2. Setting Up on a Fresh Computer

Follow these steps when moving SpinBite to a new laptop or workstation.

### Step 1: Install Required Tools
On macOS with Homebrew:
```bash
# 1. Open-source container engine (no Docker Desktop needed)
brew install colima docker docker-compose

# 2. Ingress daemon
brew install cloudflared

# 3. Flutter & Dart SDK
brew install --cask flutter

# 4. Postgres client utilities (for database restores)
brew install libpq
```

### Step 2: Start Colima Container Engine
```bash
colima start --cpu 4 --memory 8 --vm-type vz --vz-rosetta
```

Verify that Docker CLI connects to Colima:
```bash
docker context show  # Should output: colima
docker ps            # Should execute cleanly
```

### Step 3: Clone or Sync the Code Repositories
The full stack depends on two adjacent repositories:
- `~/Code/SpinBite`: Go backend, Flutter client, and deployment orchestration.
- `~/Code/crawl-menu`: PostgreSQL database container, PostGIS data, and catalog snapshots.

---

## 3. Database Initialization & Data Restore

### Step 1: Launch Database Container
From `~/Code/crawl-menu`:
```bash
cd ~/Code/crawl-menu
docker compose up -d db
```

Wait until PostgreSQL is healthy:
```bash
docker ps --filter "name=crawl_menu_db"
```

### Step 2: Restore Menu and Venue Data
Restore the snapshot dump:
```bash
export PGPASSWORD=crawl_password
pg_restore -h localhost -p 5433 -U crawl -d crawl_menu -v -c exports/crawl_menu_backup.dump
```

Verify table counts:
```bash
psql -h localhost -p 5433 -U crawl -d crawl_menu -c "SELECT count(*) FROM restaurants; SELECT count(*) FROM dishes;"
# Expected: ~12,900+ restaurants and ~76,000+ dishes
```

---

## 4. Building the Web Client & Launching Backend

### Step 1: Compile Flutter Web Release Bundle
From `~/Code/SpinBite`:
```bash
./scripts/build_web.sh
```
This script executes:
1. `flutter build web --release --dart-define-from-file=.env`
2. Generates cache-busting versioned bundle assets (`main.spinbite_v10.dart.js`, `flutter_bootstrap_v10.js`).
3. Verifies files are written to `app/build/web`.

### Step 2: Launch Go API Container
```bash
cd ~/Code/SpinBite
docker compose up -d --build spinbite-api
```

Verify local health:
```bash
curl -i http://localhost:8080/health
# Returns: {"status":"ok","database":"healthy","version":"1.0.0"}
```

---

## 5. Cloudflare Tunnel Configuration

You can manage the tunnel via the CLI or the Cloudflare Zero Trust Web Dashboard.

### Method A: CLI-Managed Tunnel (Recommended for Automation)

1. **Authenticate the CLI**:
   ```bash
   cloudflared tunnel login
   ```
   Select your domain zone in the browser window. This writes `~/.cloudflared/cert.pem`.

2. **Create Named Tunnel**:
   ```bash
   cloudflared tunnel create spinbite
   # Generates: ~/.cloudflared/<tunnel-id>.json
   ```

3. **Route DNS Records to the Tunnel**:
   ```bash
   cloudflared tunnel route dns spinbite yourdomain.org
   cloudflared tunnel route dns spinbite spinbite.yourdomain.org
   cloudflared tunnel route dns spinbite henry.yourdomain.org
   ```

4. **Write Configuration File (`~/.cloudflared/config.yml`)**:
   ```yaml
   tunnel: <tunnel-id>
   credentials-file: /Users/<username>/.cloudflared/<tunnel-id>.json

   ingress:
     - hostname: yourdomain.org
       service: http://localhost:8080
     - hostname: spinbite.yourdomain.org
       service: http://localhost:8080
     - hostname: "*.yourdomain.org"
       service: http://localhost:8080
     - service: http_status:404
   ```

5. **Install and Start as macOS System Service**:
   ```bash
   sudo cloudflared service install
   ```

### Method B: Cloudflare Zero Trust Dashboard Managed Tunnel

1. In [Cloudflare Zero Trust](https://one.dash.cloudflare.com) &rarr; **Networks** &rarr; **Tunnels** &rarr; **Create Tunnel**.
2. Copy the installation token command and execute on the Mac:
   ```bash
   sudo cloudflared service install <token>
   ```
3. Under **Public Hostname** in the tunnel configuration, add:
   - **Main Domain**:
     - Subdomain: *(blank)* | Domain: `yourdomain.org` | Service: `HTTP://localhost:8080`
   - **Subdomains**:
     - Subdomain: `*` (wildcard) | Domain: `yourdomain.org` | Service: `HTTP://localhost:8080`

---

## 6. Changing the Domain in the Future

When switching to a new domain name (e.g. from `olddomain.org` to `newdomain.org`), update the following files:

### 1. Environment File (`SpinBite/.env`)
Update the remote URLs:
```env
API_BASE_URL=https://newdomain.org
SPINBITE_WEB_BASE_URL=https://spinbite.newdomain.org
HENRY_WEB_BASE_URL=https://spinbite.newdomain.org
```

### 2. Backend Routing (`SpinBite/backend/internal/api/handlers.go`)
Update the hostname check and redirect targets:
```go
// Line ~94: Update legacy redirects
r.Get("/henry", func(w http.ResponseWriter, r *http.Request) {
    http.Redirect(w, r, "https://spinbite.newdomain.org/", http.StatusMovedPermanently)
})

// Line ~138: Update host check
if host == "newdomain.org" || host == "olddomain.org" {
    target := "https://spinbite.newdomain.org" + r.URL.RequestURI()
    http.Redirect(w, r, target, http.StatusMovedPermanently)
    return
}
```

### 3. Cloudflare Tunnel Ingress
If using CLI (`~/.cloudflared/config.yml`):
```yaml
ingress:
  - hostname: newdomain.org
    service: http://localhost:8080
  - hostname: "*.newdomain.org"
    service: http://localhost:8080
  - service: http_status:404
```
Route new DNS records:
```bash
cloudflared tunnel route dns spinbite newdomain.org
cloudflared tunnel route dns spinbite spinbite.newdomain.org
```

### 4. Rebuild Artifacts
```bash
# Rebuild Flutter Web
./scripts/build_web.sh

# Rebuild Android Release APK (per repository rules, only release APK)
cd app
flutter build apk --release --dart-define-from-file=../.env
cp build/app/outputs/flutter-apk/app-release.apk ~/syncthing/sync-all/spinbite-release.apk
cp build/app/outputs/flutter-apk/app-release.apk ~/syncthing/spinbite-release.apk

# Rebuild Go API container
cd ..
docker compose up -d --build spinbite-api
```

---

## 7. Security Hardening Checklist

All deployment environments must enforce these invariants:

1. **Loopback Port Isolation**:
   Container ports published to the host must bind to `127.0.0.1` (`127.0.0.1:8080:8080` and `127.0.0.1:5433:5432`). Never expose `0.0.0.0` to avoid opening ports to the local Wi-Fi LAN.
2. **Gatekeeper HMAC Authentication**:
   The web client is gated by a 256-character passphrase (`HENRY_ACCESS_PASSPHRASE`). The backend mints 1-year HMAC signed cookies with `SameSite=Lax`, `HttpOnly`, and `Secure`.
3. **Static Asset Rate Limiting Exemption**:
   Static assets (`.js`, `.wasm`, `.png`, fonts) must not be throttled by the API rate limiter. The rate limiter protects API endpoints (`/api/v1/*`) with a burst allowance of 60.
4. **Content Security Policy**:
   Strict CSP headers isolate REST endpoints (`default-src 'none'`) and allow required Flutter CanvasKit WebAssembly and Google Fonts resources on web routes.

---

## 8. Verification & Diagnostics

Verify the live deployment from any external terminal:

```bash
# 1. Verify API Health (Apex)
curl -s -i --doh-url https://1.1.1.1/dns-query https://yourdomain.org/health

# 2. Verify Database Candidates
curl -s -i --doh-url https://1.1.1.1/dns-query "https://yourdomain.org/api/v1/wheel/candidates?mode=restaurant&count=8"

# 3. Verify Apex Root Redirect
curl -s -i --doh-url https://1.1.1.1/dns-query https://yourdomain.org/
# Expect: HTTP 301 Moved Permanently -> https://spinbite.yourdomain.org/

# 4. Verify Web Client Gatekeeper
curl -s -i --doh-url https://1.1.1.1/dns-query https://spinbite.yourdomain.org/
# Expect: HTTP 200 OK (HTML Unlock Gate)

# 5. Check Cloudflare Service Logs on Mac
tail -n 50 /Library/Logs/com.cloudflare.cloudflared.err.log

# 6. Check Container Status
docker ps
docker logs --tail 50 spinbite_api
```
