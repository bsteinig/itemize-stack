# Development Proxy Configuration

This directory contains the nginx configuration for the **local development proxy**, which serves the frontend and backend under a single origin during development.

> **Production note:** Production does not use nginx at all. A single unified
> container (`ghcr.io/bsteinig/itemize-stack`) serves both the API and the built
> SPA, with Traefik in front for TLS and host routing — see
> [Production deployment](../docs/deployment.md).

## Overview

The proxy presents the Vite dev server and the GraphQL backend under a **single origin and port**, eliminating CORS issues in development.

```
                    ┌─────────────────────────────────────────┐
                    │        nginx dev proxy (:9090)          │
                    │                                         │
User ──────────────▶│  /          → localhost:5173 (Vite)    │
  :9090             │  /graphql   → localhost:3000           │
                    │  /api/auth/ → localhost:3000           │
                    │  /health    → localhost:3000           │
                    └─────────────────────────────────────────┘
```

## Files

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

4. Access the app at: **http://localhost:9090**

The proxy binds to `127.0.0.1` by default. For device testing, prefer
[`./dev.sh --lan [IPv4]`](../docs/development.md#testing-on-phones-and-other-devices),
which also configures auth and frontend URLs. `./scripts/dev-proxy.sh start --lan`
only exposes the proxy on all IPv4 interfaces; it does not configure those
application settings. Stop an existing proxy before changing network mode.
LAN startup renders `logs/nginx-dev.conf`, leaving the checked-in config unchanged.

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

### Environment Configuration

When using the development proxy, your environment variables should point to the proxy:

**Backend (itemize-graphql/.env):**
```bash
PORT=3000
HOST=0.0.0.0
BETTER_AUTH_URL=http://localhost:9090
CORS_ORIGIN=*
```

**Frontend (itemize-web/.env):**
```bash
VITE_API_URL=http://localhost:9090
VITE_GRAPHQL_URL=http://localhost:9090/graphql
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

**Port 9090 already in use:**
- Stop any other services using port 9090
- Or modify the `listen 127.0.0.1:9090;` line in `nginx.dev.conf` to use a different port

**nginx command not found:**
- Install nginx using your package manager (see Prerequisites)

**Connection refused errors:**
- Make sure both frontend (port 5173) and backend (port 3000) are running
- Check that the ports match your environment configuration

**Vite HMR not working:**
- The configuration includes WebSocket support for Vite's hot module replacement
- If issues persist, try accessing Vite directly at `localhost:5173` to verify HMR works

**Auth cookies not working:**
- Make sure `BETTER_AUTH_URL` in backend .env points to the proxy: `http://localhost:9090`
- Cookies are forwarded through the proxy automatically
