#!/usr/bin/env bash
set -euo pipefail

# SpinBite Secure Host Exposer Script
# Provides an encrypted public tunnel to the locally running SpinBite Go API.

PORT="${PORT:-8080}"
HOST="${HOST:-127.0.0.1}"

echo "=========================================================="
echo "SpinBite Secure API Host Exposer"
echo "Target local backend: http://${HOST}:${PORT}"
echo "=========================================================="

# Check if local API server is responding on target port
if ! curl -s -m 2 "http://${HOST}:${PORT}/health" > /dev/null 2>&1; then
  echo "Warning: No running API server detected at http://${HOST}:${PORT}/health"
  echo "Start the backend server in another terminal via:"
  echo "  cd backend && go run ./cmd/server"
  echo ""
fi

# Determine available secure tunneling provider
if command -v cloudflared > /dev/null 2>&1; then
  if [ -f "$HOME/.cloudflared/config.yml" ]; then
    PUBLIC_URL="${API_BASE_URL:-https://api.yourdomain.com}"
    echo "Public domain: ${PUBLIC_URL}"
    echo "Press Ctrl+C to terminate the tunnel."
    echo ""
    exec cloudflared tunnel run spinbite
  fi
  echo "Launching Cloudflare Tunnel (Recommended: zero open ports, DDoS protection, free TLS)..."
  echo "Press Ctrl+C to terminate the tunnel."
  echo ""
  exec cloudflared tunnel --url "http://${HOST}:${PORT}"
elif command -v ngrok > /dev/null 2>&1; then
  echo "Cloudflared not found. Using installed ngrok tunnel..."
  echo "Press Ctrl+C to terminate the tunnel."
  echo ""
  exec ngrok http "${PORT}"
else
  echo "Error: Neither cloudflared nor ngrok is installed."
  echo ""
  echo "To install Cloudflare Tunnel (free, zero router port forwarding):"
  echo "  brew install cloudflared"
  echo "  cloudflared tunnel --url http://${HOST}:${PORT}"
  echo ""
  echo "Or to authenticate ngrok:"
  echo "  ngrok config add-authtoken <your-token>"
  echo "  ngrok http ${PORT}"
  exit 1
fi

