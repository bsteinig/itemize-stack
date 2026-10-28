# Scripts Directory

This directory contains development utilities and PostgreSQL initialization
scripts for the Itemize stack.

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

### check.sh

Runs every local quality check: `pnpm verify` in both packages (format, lint,
typecheck, tests, and the backend PostgreSQL suites in a throwaway Docker
container), then `check-schema-drift.sh`. `--quick` runs only `pnpm check`.

### check-schema-drift.sh

Prints the backend GraphQL schema, regenerates the `itemize-web` artifacts into a
temporary directory, and fails if the committed `itemize-web/schema.graphql` or
`itemize-web/src/graphql/` differ. Never modifies the working tree.

### test-dev.sh

`bash scripts/test-dev.sh` checks opt-in database reset behavior, reset-only
command ordering, incompatible flags, and failure propagation with mocked Docker
and pnpm commands. It never resets or connects to a database or starts app services.

## Releases

See [Releasing Itemize](../docs/releasing.md) for the version scheme and the
full checklist.

### release.sh

`scripts/release.sh <version> [--dry-run]` runs release preflight checks: clean
`main` that matches `origin/main`, a new tag newer than the last release, a
release-notes entry for the version, and pinned submodule commits that are on
their `main`. Without `--dry-run`, it asks for confirmation, then creates and
pushes the annotated `v<version>` tag. Pushing the tag publishes the image as
`latest` and creates the GitHub Release.

### release-notes.mjs

`node scripts/release-notes.mjs <check|title|render> <version>` reads
`itemize-web/src/content/release-notes.json`. `check` validates the newest entry
(and, with `--after <previous>`, the version ordering); `render` prints the
Markdown GitHub Release body. It is dependency-free so CI can run it directly.

### changes-since-release.sh

`scripts/changes-since-release.sh [from] [to]` lists stack and image-submodule
commits since the latest release tag (or between two refs), for drafting notes.

### ci/image-version.sh

Prints the `version` and `commit` that CI bakes into the image, as GitHub
Actions outputs: the tag version on release tags, otherwise
`<last-release>+<commits>.g<sha>`.

## Production Deployment

There is no `deploy-local.sh` helper. Deploy the unified app image and PostgreSQL
with Docker Compose from the repository root, following
[Production deployment](../docs/deployment.md). That runbook covers
credentials, Traefik networking, pulling images, updates, and verification.

### postgres/init-extensions.sql

Mounted by the root production and development Compose files into
`/docker-entrypoint-initdb.d`. PostgreSQL runs it when initializing an empty
database volume. The file is now a comment-only compatibility stub: backend
migrations own search extensions and indexes for both fresh and existing
databases, and `dev.sh` no longer reapplies initialization SQL.

Production migrations run in the app container's entrypoint. Optional extension
binaries and preload settings remain operator-provisioned; see
[search installation](../docs/deployment.md#search-installation) for permissions
and late BM25 enablement.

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
