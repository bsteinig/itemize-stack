#!/usr/bin/env bash
set -euo pipefail

# Enable debug mode if DEBUG=1
if [[ "${DEBUG:-}" == "1" ]]; then
  set -x
fi

# Simple local deploy using existing docker-compose.yml
# - Logs into GHCR so private images can be pulled
# - Pulls latest images and starts services
#
# Requirements:
#   - Docker with compose plugin
#   - Either:
#       * gh CLI authenticated to github.com (preferred), OR
#       * GHCR_USER and GHCR_TOKEN env vars set, OR
#       * You will be prompted for username/token
#
# Notes:
# - Token must have at least read:packages scope to pull from ghcr.io
# - Compose file used defaults to the repo root docker-compose.yml

COMPOSE_FILE=${COMPOSE_FILE:-docker-compose.yml}
GHCR_HOST=${GHCR_HOST:-ghcr.io}

echo "Using compose file: $COMPOSE_FILE"
echo "Target registry: $GHCR_HOST"

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker is required" >&2
  exit 1
fi
if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: docker compose plugin is required" >&2
  exit 1
fi
if [[ ! -f "$COMPOSE_FILE" ]]; then
  echo "ERROR: compose file not found: $COMPOSE_FILE" >&2
  exit 1
fi

# Try to determine GH username and token
GHCR_USER=${GHCR_USER:-}
GHCR_TOKEN=${GHCR_TOKEN:-}

if [[ -n "${GHCR_USER}" ]]; then
  echo "Using provided GHCR_USER from environment."
fi

if [[ -z "${GHCR_USER}" ]] && command -v gh >/dev/null 2>&1; then
  echo "Attempting to resolve username via gh CLI..."
  if gh auth status -h github.com >/dev/null 2>&1; then
    GHCR_USER=$(gh api user -q .login || true)
    echo "Resolved username: ${GHCR_USER}"
  else
    echo "gh CLI not authenticated or status check failed."
  fi
fi

if [[ -n "${GHCR_TOKEN}" ]]; then
  echo "Using provided GHCR_TOKEN from environment."
fi

if [[ -z "${GHCR_TOKEN}" ]] && command -v gh >/dev/null 2>&1; then
  echo "Attempting to resolve token via gh CLI..."
  if gh auth status -h github.com >/dev/null 2>&1; then
    # Ensure we have read:packages scope; ignore failure if not supported
    gh auth refresh -h github.com -s read:packages >/dev/null 2>&1 || true
    GHCR_TOKEN=$(gh auth token || true)
    echo "Resolved token from gh CLI."
  fi
fi

# Prompt if still missing
if [[ -z "${GHCR_USER}" ]]; then
  read -r -p "GitHub username: " GHCR_USER
fi
if [[ -z "${GHCR_TOKEN}" ]]; then
  read -r -s -p "GitHub Personal Access Token (with read:packages): " GHCR_TOKEN
  echo
fi

# Login to GHCR
if ! echo "$GHCR_TOKEN" | docker login "$GHCR_HOST" -u "$GHCR_USER" --password-stdin; then
  echo "ERROR: docker login to $GHCR_HOST failed" >&2
  exit 1
fi

# Pull and start
echo "Pulling images defined in $COMPOSE_FILE..."
docker compose -f "$COMPOSE_FILE" pull

echo "Starting services..."
docker compose -f "$COMPOSE_FILE" up -d

echo "Deployment complete. Current status:"
docker compose -f "$COMPOSE_FILE" ps