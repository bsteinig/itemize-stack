# Itemize Stack

This repository contains the full stack for the Itemize application, including the GraphQL backend and React frontend.

## Local Deployment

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
