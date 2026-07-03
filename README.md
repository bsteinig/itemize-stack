# Itemize Stack

This repository contains the full stack for the Itemize application, including the GraphQL backend and React frontend.

## Repository Structure

- `itemize-graphql/` - Backend GraphQL server (Fastify + Mercurius)
- `itemize-web/` - Frontend React application (Vite + TanStack Router)
- `gateway/` - Nginx config for the local development proxy
- `scripts/` - Utility scripts for development, deployment, and maintenance
- `context/` - Design documents and product specifications

## Development Setup

### Prerequisites

- Node.js (v18+)
- pnpm
- Docker (for PostgreSQL)
- nginx (for the development proxy)

### Quick Start

The easiest way to start development is using the `dev.sh` script which handles Postgres and all services:

```bash
# Install dependencies first
cd itemize-graphql && pnpm install && cd ..
cd itemize-web && pnpm install && cd ..

# Start everything (Postgres, backend, frontend, proxy)
./dev.sh

# Or with verbose output
./dev.sh -v
```

This will:
1. Start a PostgreSQL container (if not already running)
2. Start the GraphQL backend with hot reload
3. Start the frontend with hot reload
4. Start the nginx proxy

Access the app at: http://localhost:9090

**Manual setup (alternative):**

```bash
# Terminal 1: Start Postgres
docker compose -f docker-compose.dev-postgres.yml up -d

# Terminal 2: Backend (port 3000)
cd itemize-graphql
DATABASE_URL="postgresql://itemize:itemize@localhost:5432/itemize" pnpm dev

# Terminal 3: Frontend (port 5173)
cd itemize-web
pnpm dev

# Terminal 4: nginx proxy (port 9090)
./scripts/dev-proxy.sh start
```

**Stopping development:**
- Press Ctrl+C if using `dev.sh`
- Postgres keeps running between sessions for faster startup
- To stop Postgres: `docker compose -f docker-compose.dev-postgres.yml down`

See [gateway/README.md](gateway/README.md) for detailed proxy documentation.

## Production Deployment

Production runs a **single unified app container** (`ghcr.io/bsteinig/itemize-stack`) behind Traefik. The Fastify server handles the API and also serves the built SPA (with an `index.html` fallback for client-side routes) — there is no nginx anywhere in the production stack.

- No CORS configuration needed (everything is same-origin)
- Two containers total: the app and PostgreSQL
- TLS termination and host routing handled by Traefik
- Bundled PostgreSQL for easy self-hosting

```bash
docker compose -f docker-compose.prod.yml up -d
```

**Architecture:**
```
Internet ──▶ Traefik (HTTPS, itemize.oceanus.sh)
               │
               └── itemize-stack:4000 (Fastify)
                     ├── /graphql, /graphiql      GraphQL API
                     ├── /api/*                   REST endpoints (auth, uploads, images)
                     ├── /health, /ready, /metrics
                     └── /*                       React SPA (static files + index.html fallback)

itemize-stack ──▶ postgres:5432 (PostgreSQL)
```

The unified image is built from the root `Dockerfile` (frontend built without `VITE_API_URL`/`VITE_GRAPHQL_URL`, so it defaults to same-origin) and published by `.github/workflows/ci-cd.yml`. Vite's content-hashed assets are served with immutable 1-year caching; response compression is handled by Traefik's `compress` middleware.

### Configuration

The deployment uses `docker-compose.prod.yml` by default. You can customize the deployment by setting environment variables before running the script or by modifying the `.env` file (if you create one).

**Environment Variables:**

| Variable | Default | Description |
|----------|---------|-------------|
| `DATABASE_URL` | (built from below) | Full connection string (overrides individual vars) |
| `POSTGRES_USER` | `itemize` | Database user (for bundled Postgres) |
| `POSTGRES_PASSWORD` | `itemize` | Database password (for bundled Postgres) |
| `POSTGRES_DB` | `itemize` | Database name (for bundled Postgres) |
| `BETTER_AUTH_SECRET` | (change this!) | Secret key for authentication |
| `BETTER_AUTH_URL` | (empty) | The public URL of the API |
| `CORS_ORIGIN` | `*` | Allowed origins for CORS |
| `ENABLE_GRAPHIQL` | `false` | Expose the GraphiQL UI at `/graphiql` |

### Using an External Database

To use a managed PostgreSQL instance (Supabase, Neon, RDS, etc.):

```bash
DATABASE_URL="postgresql://user:pass@host:5432/dbname" \
  docker compose -f docker-compose.prod.yml up -d
```

When `DATABASE_URL` is set, the bundled Postgres container still starts but won't be used.

## Database Migrations

Migrations are managed with Drizzle Kit:

```bash
cd itemize-graphql

# Generate new migrations after schema changes
pnpm db:generate

# Apply migrations to database
pnpm db:migrate
```

## Azure Blob Backup

Daily backup of the PostgreSQL data to Azure Blob Storage with automatic pruning.
Keeps only the most recent **14** backups by default.

### Requirements

- Linux host
- Azure CLI (`az`) installed and configured on the host
- Root access (for `/etc` and `/etc/cron.d`)

### Defaults

- Data directory: `/srv/itemize/data`
- Repo location: `/opt/itemize-azure-backup`
- Azure container: `itemize-backups`
- Backup prefix: `itemize-backup-`
- Backups kept: `14`
- Cron: daily at `03:30`

### Installation

```bash
cd /path/to/itemize-stack
sudo ./scripts/install_azure.sh
```
