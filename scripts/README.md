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

## Production Backups

### install_azure.sh

Installs a root-owned cron job for daily, weekly, or monthly backups to Azure
Blob Storage. The installer configures Azure credentials, retention, and Docker
resource names.

```bash
sudo ./scripts/install_azure.sh
```

### backup_azure.sh

Creates a consistent PostgreSQL and media snapshot, restarts the app, uploads
the archive and SHA-256 checksum, and prunes expired remote backups. The
installer copies this script to `/usr/local/sbin/itemize-backup-azure`; it can
also be run directly with the documented environment variables.

### uninstall_azure.sh

Removes the installed cron job, root-only credentials, and installed backup
executable. It deliberately preserves Azure blobs, logs, and failed-upload
archives.

See [Automated Azure backups](../docs/azure-backups.md) for requirements,
configuration, verification, failure behavior, and restore instructions.

## Notes

- All scripts are designed to be run from the project root
- Scripts use relative paths that work regardless of where the scripts directory is located
- The dev-proxy.sh script can be run without sudo
