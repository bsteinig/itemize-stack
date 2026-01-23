# Itemize Stack

This repository contains the full stack for the Itemize application, including the GraphQL backend and React frontend.

## Repository Structure

- `itemize-graphql/` - Backend GraphQL server (Fastify + Mercurius)
- `itemize-web/` - Frontend React application (Vite + TanStack Router)
- `gateway/` - Nginx reverse proxy configurations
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
docker compose -f docker-compose.postgres.yml up -d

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
- To stop Postgres: `docker compose -f docker-compose.postgres.yml down`

See [gateway/README.md](gateway/README.md) for detailed proxy documentation.

## Gateway Deployment

The gateway deployment uses an nginx reverse proxy to serve both frontend and backend under a **single port**. This is the recommended approach because:

- No CORS configuration needed (everything is same-origin)
- Single port to expose (simpler firewall rules)
- Host/domain agnostic - works with any hostname
- Easy to put behind Nginx Proxy Manager or any reverse proxy
- Bundled PostgreSQL for easy self-hosting

```bash
# Quick start (app available at http://localhost:8080)
docker compose -f docker-compose.gateway.yml up -d

# Custom port
ITEMIZE_PORT=9090 docker compose -f docker-compose.gateway.yml up -d
```

**Architecture:**
```
User :8080 ──▶ itemize-gateway (nginx)
                 │
                 ├── /          → itemize-web:80    (React SPA)
                 ├── /graphql   → itemize-graphql:4000
                 ├── /api/auth/ → itemize-graphql:4000
                 ├── /health    → itemize-graphql:4000
                 └── /metrics   → itemize-graphql:4000

itemize-graphql ──▶ postgres:5432 (PostgreSQL)
```

**With Nginx Proxy Manager:**

1. Create a Proxy Host in NPM
2. Domain: `itemize.yourdomain.com`
3. Forward to: `itemize-gateway:80`
4. Connect NPM to the `itemize-network`:
   ```bash
   docker network connect itemize-network nginx-proxy-manager
   ```
5. Enable SSL as usual

See [gateway/README.md](gateway/README.md) for more details.

### Configuration

The deployment uses `docker-compose.gateway.yml` by default. You can customize the deployment by setting environment variables before running the script or by modifying the `.env` file (if you create one).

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
| `ITEMIZE_PORT` | `8080` | The port to expose the gateway on |

### Using an External Database

To use a managed PostgreSQL instance (Supabase, Neon, RDS, etc.):

```bash
DATABASE_URL="postgresql://user:pass@host:5432/dbname" \
  docker compose -f docker-compose.gateway.yml up -d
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
