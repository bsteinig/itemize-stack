# Itemize Stack

This repository contains the full stack for the Itemize application, including the GraphQL backend and React frontend.

## Deployment Options

### Option 1: Gateway Deployment (Recommended)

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

### Option 2: Direct Deployment (Legacy)

You can deploy the production images locally using the provided `deploy-local.sh` script. This script handles authentication with the GitHub Container Registry (GHCR), pulls the latest images, and starts the services.

### Prerequisites

- **Docker** with Docker Compose plugin installed.
- **GitHub Account** with access to the repository packages.
- (Optional) **GitHub CLI (`gh`)** for easier authentication.

### Usage

1.  **Make the script executable** (if not already):
    ```bash
    chmod +x deploy-local.sh
    ```

2.  **Run the script**:
    ```bash
    ./deploy-local.sh
    ```

### Authentication Methods

The script supports three ways to authenticate with GHCR:

1.  **GitHub CLI (Preferred)**:
    If you have the `gh` CLI installed and authenticated (`gh auth login`), the script will automatically use your credentials.
    *   Ensure you have the `read:packages` scope. The script attempts to refresh this scope if needed.

2.  **Environment Variables**:
    You can pre-set your credentials to avoid prompts:
    ```bash
    export GHCR_USER="your-username"
    export GHCR_TOKEN="your-personal-access-token" # Must have read:packages scope
    ./deploy-local.sh
    ```

3.  **Interactive Prompt**:
    If no credentials are found, the script will prompt you to enter your GitHub username and a Personal Access Token (PAT).

### Configuration

The deployment uses `docker-compose.yml` by default. You can customize the deployment by setting environment variables before running the script or by modifying the `.env` file (if you create one).

Key variables in `docker-compose.yml`:
- `BETTER_AUTH_SECRET`: Secret key for authentication (Change this!).
- `BETTER_AUTH_URL`: The public URL of the API.
- `CORS_ORIGIN`: The public URL of the frontend.

To use a different compose file:
```bash
export COMPOSE_FILE=docker-compose.prod.yml
./deploy-local.sh
```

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
sudo git clone https://github.com/yourname/itemize-azure-backup.git /opt/itemize-azure-backup
cd /opt/itemize-azure-backup
sudo chmod +x install_azure.sh backup_azure.sh
sudo ./install_azure.sh
