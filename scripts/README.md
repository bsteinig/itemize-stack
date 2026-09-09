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

This directory does not contain automated Azure or other cloud backup scripts.
In particular, `install_azure.sh`, `backup_azure.sh`, and
`uninstall_azure.sh` are not available and must not be relied on for recovery.

A complete production backup must capture PostgreSQL and the `itemize-media`
volume from the same quiesced point in time. The workspace ZIP export omits
photos and is not a complete database-and-media backup. See
[Persistent Media and Backups](../README.md#persistent-media-and-backups) for
the existing-deployment migration procedure, verification steps, rollback
guidance, and current backup limitations.

## Notes

- All scripts are designed to be run from the project root
- Scripts use relative paths that work regardless of where the scripts directory is located
- The dev-proxy.sh script can be run without sudo
