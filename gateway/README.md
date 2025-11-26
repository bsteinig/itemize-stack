# Gateway / Proxy Configuration

This directory contains nginx configurations for proxying the Itemize frontend and backend under a single origin.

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

- `nginx.conf` - Production configuration (for Docker)
- `nginx.dev.conf` - Development configuration (for local development)

## Development Proxy

The development proxy (`nginx.dev.conf`) allows you to run your frontend and backend services under a single origin during development, avoiding CORS issues.

### Prerequisites

Install nginx:
```bash
# Ubuntu/Debian
sudo apt install nginx

# macOS
brew install nginx

# Fedora
sudo dnf install nginx

# Arch
sudo pacman -S nginx
```

### Quick Start

1. Start your backend:
```bash
cd itemize-graphql
pnpm dev
```

2. Start your frontend:
```bash
cd itemize-web
pnpm dev
```

3. Start the nginx proxy:
```bash
./scripts/dev-proxy.sh start
```

4. Access the app at: **http://localhost:8080**

### Proxy Script Usage

```bash
./scripts/dev-proxy.sh [command]

Commands:
  start   - Start the nginx development proxy
  stop    - Stop the nginx development proxy
  restart - Restart the nginx development proxy
  status  - Check if nginx is running
  clean   - Clean/truncate all nginx log files
```

### Manual nginx Commands

If you prefer to run nginx manually:

```bash
# Start
nginx -c $(pwd)/gateway/nginx.dev.conf -p $(pwd)

# Stop
nginx -s stop -c $(pwd)/gateway/nginx.dev.conf -p $(pwd)

# Reload config
nginx -s reload -c $(pwd)/gateway/nginx.dev.conf -p $(pwd)
```

### URL Mapping (Development)

| Path | Proxies To | Description |
|------|------------|-------------|
| `/` | `localhost:5173` | Vite frontend (with HMR) |
| `/graphql` | `localhost:3000` | GraphQL API endpoint |
| `/graphiql` | `localhost:3000` | GraphiQL UI |
| `/api/auth/*` | `localhost:3000` | Better Auth endpoints |
| `/health` | `localhost:3000` | Health check |
| `/metrics` | `localhost:3000` | Prometheus metrics |

### Environment Configuration

When using the development proxy, your environment variables should point to the proxy:

**Backend (itemize-graphql/.env):**
```bash
PORT=3000
HOST=0.0.0.0
BETTER_AUTH_URL=http://localhost:8080
CORS_ORIGIN=*
```

**Frontend (itemize-web/.env):**
```bash
VITE_API_URL=http://localhost:8080
VITE_GRAPHQL_URL=http://localhost:8080/graphql
```

### Logs

Logs are written to the `logs/` directory:
- `logs/nginx-dev-access.log` - Access logs
- `logs/nginx-dev-error.log` - Error logs
- `logs/nginx-dev.pid` - Process ID file

**Log Management:**
- Logs are automatically rotated when they exceed 10MB
- Last 3 rotated logs are kept, older ones are deleted
- Check log sizes: `./scripts/dev-proxy.sh status`
- Clean all logs: `./scripts/dev-proxy.sh clean`

### Troubleshooting

**Port 8080 already in use:**
- Stop any other services using port 8080
- Or modify the `listen 8080;` line in `nginx.dev.conf` to use a different port

**nginx command not found:**
- Install nginx using your package manager (see Prerequisites)

**Connection refused errors:**
- Make sure both frontend (port 5173) and backend (port 3000) are running
- Check that the ports match your environment configuration

**Vite HMR not working:**
- The configuration includes WebSocket support for Vite's hot module replacement
- If issues persist, try accessing Vite directly at `localhost:5173` to verify HMR works

**Auth cookies not working:**
- Make sure `BETTER_AUTH_URL` in backend .env points to the proxy: `http://localhost:8080`
- Cookies are forwarded through the proxy automatically

## Production Deployment

### Routes (Production)

| Path | Destination | Description |
|------|-------------|-------------|
| `/` | `itemize-web:80` | React SPA (frontend) |
| `/graphql` | `itemize-graphql:4000` | GraphQL API |
| `/graphiql` | `itemize-graphql:4000` | GraphiQL UI (if enabled) |
| `/api/auth/*` | `itemize-graphql:4000` | Better Auth endpoints |
| `/health` | `itemize-graphql:4000` | Health check |
| `/metrics` | `itemize-graphql:4000` | Prometheus metrics |

### Usage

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
