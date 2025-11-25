# Gateway Deployment for Itemize

This folder contains the nginx configuration for the unified gateway deployment pattern.

## Overview

The gateway pattern puts an nginx reverse proxy in front of both the frontend and backend services, presenting them under a **single origin and port**. This eliminates CORS issues and makes the deployment host-agnostic.

```
                    ┌─────────────────────────────────────────┐
                    │           itemize-gateway               │
                    │              (nginx)                    │
                    │                                         │
User ──────────────▶│  /          → itemize-web:80           │
  :8080             │  /graphql   → itemize-graphql:4000     │
                    │  /api/auth/ → itemize-graphql:4000     │
                    │  /health    → itemize-graphql:4000     │
                    │  /metrics   → itemize-graphql:4000     │
                    └─────────────────────────────────────────┘
```

## Files

- `nginx.conf` - Gateway nginx configuration that routes requests to appropriate services

## Routes

| Path | Destination | Description |
|------|-------------|-------------|
| `/` | `itemize-web:80` | React SPA (frontend) |
| `/graphql` | `itemize-graphql:4000` | GraphQL API |
| `/graphiql` | `itemize-graphql:4000` | GraphiQL UI (if enabled) |
| `/api/auth/*` | `itemize-graphql:4000` | Better Auth endpoints |
| `/health` | `itemize-graphql:4000` | Health check |
| `/metrics` | `itemize-graphql:4000` | Prometheus metrics |

## Usage

From the root of the repository:

```bash
# Start with default port (8080)
docker compose -f docker-compose.gateway.yml up -d

# Start with custom port
ITEMIZE_PORT=9090 docker compose -f docker-compose.gateway.yml up -d
```

## With Nginx Proxy Manager

If you're using Nginx Proxy Manager for HTTPS/domain management:

1. Create a new Proxy Host in NPM
2. Set the domain (e.g., `itemize.example.com`)
3. Forward to:
   - Hostname: `itemize-gateway` (Docker service name)
   - Port: `80`
4. Enable SSL via Let's Encrypt
5. Make sure NPM is on the same Docker network (`itemize-network`)

To connect NPM to the itemize network:
```bash
docker network connect itemize-network nginx-proxy-manager
```
