# Itemize Stack

This repository contains the full stack for the Itemize application, including the GraphQL backend and React frontend.

## Repository Structure

- `itemize-graphql/` - Backend GraphQL server (Fastify + Mercurius)
- `itemize-web/` - Frontend React application (Vite + TanStack Router)
- `gateway/` - Nginx reverse proxy configurations
- `scripts/` - Utility scripts for development, deployment, and maintenance
- `context/` - Design documents and product specifications
- `data/` - SQLite database files (gitignored)

## Development Setup

### Prerequisites

- Node.js (v18+)
- pnpm
- nginx (for the development proxy)

### Quick Start

1. **Install dependencies:**
```bash
# Backend
cd itemize-graphql
pnpm install

# Frontend
cd ../itemize-web
pnpm install
```

2. **Start the services:**

In separate terminals:

```bash
# Terminal 1: Backend (port 3000)
cd itemize-graphql
pnpm dev

# Terminal 2: Frontend (port 5173)
cd itemize-web
pnpm dev

# Terminal 3: nginx proxy (port 9090)
./scripts/dev-proxy.sh start
```

3. **Access the app:** http://localhost:9090

The nginx proxy unifies frontend and backend under a single origin, avoiding CORS issues in development.

**Stopping the proxy:**
```bash
./scripts/dev-proxy.sh stop
```

See [gateway/README.md](gateway/README.md) for detailed proxy documentation.

## Gateway Deployment

The gateway deployment uses an nginx reverse proxy to serve both frontend and backend under a **single port**. This is the recommended approach because:

- ✅ No CORS configuration needed (everything is same-origin)
- ✅ Single port to expose (simpler firewall rules)
- ✅ Host/domain agnostic - works with any hostname
- ✅ Easy to put behind Nginx Proxy Manager or any reverse proxy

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

Key variables in `docker-compose.gateway.yml`:
- `BETTER_AUTH_SECRET`: Secret key for authentication (Change this!).
- `BETTER_AUTH_URL`: The public URL of the API.
- `CORS_ORIGIN`: The public URL of the frontend.

## Azure Blob Backup

Daily backup of the Itemize data directory to Azure Blob Storage with automatic pruning.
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
