# Scripts Directory

This directory contains utility scripts for development, deployment, and maintenance of the Itemize stack.

## Development Scripts

### dev-proxy.sh

Development nginx proxy that unifies frontend and backend under a single origin.

**Usage:**
```bash
./scripts/dev-proxy.sh [command]

Commands:
  start   - Start the nginx development proxy
  stop    - Stop the nginx development proxy
  restart - Restart the nginx development proxy
  status  - Check if nginx is running (includes log sizes)
  clean   - Clean/truncate all nginx log files
```

**What it does:**
- Proxies frontend (localhost:5173) and backend (localhost:3000) to localhost:9090
- Eliminates CORS issues in development
- Automatically rotates logs over 10MB (keeps last 3)
- Includes WebSocket support for Vite HMR

**See also:** [../gateway/README.md](../gateway/README.md)

## Deployment Scripts

### deploy-local.sh

Deploys production Docker images locally using GitHub Container Registry.

**Usage:**
```bash
./scripts/deploy-local.sh
```

**Requirements:**
- Docker and Docker Compose
- GitHub authentication for GHCR (script will prompt)

## Azure Backup Scripts

Scripts for automated Azure Blob Storage backups of the Itemize data directory.

### install_azure.sh

Interactive installer for setting up automated Azure backups.

**Usage:**
```bash
sudo ./scripts/install_azure.sh
```

**What it does:**
- Prompts for Azure Storage account credentials
- Creates `/etc/itemize-azure-backup.env` with configuration
- Sets up daily cron job (03:30) for automatic backups
- Creates Azure Blob container if it doesn't exist

**Requirements:**
- Root access
- Azure CLI (`az`) installed and configured

### backup_azure.sh

Performs the actual backup to Azure Blob Storage.

**Usage:**
```bash
# Manual backup (after install_azure.sh)
sudo bash -c 'source /etc/itemize-azure-backup.env && ./scripts/backup_azure.sh'
```

**What it does:**
- Creates timestamped .tar.gz archive of data directory
- Uploads to Azure Blob Storage
- Automatically prunes old backups (keeps last 14 by default)
- Logs to `/var/log/itemize-azure-backup.log`

### uninstall_azure.sh

Removes Azure backup configuration and cron job.

**Usage:**
```bash
sudo ./scripts/uninstall_azure.sh
```

**What it removes:**
- `/etc/itemize-azure-backup.env`
- `/etc/cron.d/itemize-azure-backup`
- Does NOT delete existing backups in Azure

## Notes

- All scripts are designed to be run from the project root
- Scripts use relative paths that work regardless of where the scripts directory is located
- The dev-proxy.sh script can be run without sudo
- Azure scripts require root access for system-wide configuration
