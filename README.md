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
| `IMAGE_STORAGE_PATH` | `/app/data/images` | Filesystem path for uploaded images; production Compose mounts the durable `itemize-media` volume at `/app/data` |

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

## Persistent Media and Backups

Production Compose stores uploaded images in the `itemize-media` named volume.
The volume is mounted at `/app/data`, while the application writes images under
`/app/data/images`. The image prepares `/app/data` for the non-root application
user (UID/GID `1001`), and Docker initializes a new empty named volume from that
directory. Do not replace this with a bind mount unless its root is writable by
UID/GID `1001`.

### Automated Azure Blob backups

Itemize includes a root-installed cron backup for the bundled PostgreSQL
database and `itemize-media` volume. It briefly stops the app to capture both
from the same point in time, restarts the app before uploading, checksums each
archive with SHA-256, and retains a configurable number of Azure blobs.

```bash
sudo ./scripts/install_azure.sh
```

The installer supports daily, weekly, and monthly schedules. See
[Automated Azure backups](docs/azure-backups.md) for prerequisites, setup,
verification, retention behavior, and the restore runbook.

### New installations

No media migration is needed. Starting the production Compose stack creates the
volume automatically. Confirm the mount before accepting uploads:

```bash
docker inspect itemize-stack \
  --format '{{range .Mounts}}{{if eq .Destination "/app/data"}}{{.Name}} -> {{.Destination}}{{end}}{{end}}'
```

### Existing installations

**Do not recreate or update the app container before preserving its current
`/app/data` directory.** Adding the new mount hides files in the old container's
writable layer. The following is an operator runbook, not an automatic
migration. Adapt database commands for external PostgreSQL providers. Run the
command blocks in the same fresh Bash shell so exported variables remain set
and failures stop the procedure. These host commands target Linux (including
GNU `stat -c`). The procedure assumes the default `/app/data/images` layout. If
the original container inspection shows a custom `IMAGE_STORAGE_PATH` or media
mount, stop and adapt every source, target, and verification path first.

1. Create a unique, owner-only working directory on storage with enough free
   space. Record its path outside the shell session.

   ```bash
   set -euo pipefail
   umask 077
   MIGRATION_DIR="$(mktemp -d "$PWD/itemize-media-migration.XXXXXX")"
   export MIGRATION_DIR
   mkdir "$MIGRATION_DIR/media-data"
   test "$(stat -c %a "$MIGRATION_DIR")" = 700
   printf 'Migration files: %s\n' "$MIGRATION_DIR"
   ```

2. Before changing the deployment, save the running container's effective
   configuration and immutable image identity. The inspect output contains
   secrets, so keep the directory protected. Export the original image as well;
   a tag alone is not a backup.

   ```bash
   ORIGINAL_IMAGE_ID="$(docker inspect itemize-stack --format '{{.Image}}')"
   export ORIGINAL_IMAGE_ID
   docker inspect itemize-stack > "$MIGRATION_DIR/original-container-inspect.json"
   docker image inspect "$ORIGINAL_IMAGE_ID" > "$MIGRATION_DIR/original-image-inspect.json"
   printf '%s\n' "$ORIGINAL_IMAGE_ID" > "$MIGRATION_DIR/original-image-id"
   docker image save "$ORIGINAL_IMAGE_ID" \
     --output "$MIGRATION_DIR/original-image.tar"
   test -s "$MIGRATION_DIR/original-image.tar"
   ```

3. Quiesce uploads and all other writes by enabling the site's maintenance
   controls or stopping the app container. Do not remove it. Copy the complete
   data directory, then create a matching PostgreSQL backup while writes remain
   stopped.

   ```bash
   docker stop itemize-stack
   docker cp itemize-stack:/app/data/. "$MIGRATION_DIR/media-data/"
   test -d "$MIGRATION_DIR/media-data/images"
   find "$MIGRATION_DIR/media-data/images" -type f | wc -l
   docker exec itemize-postgres sh -c \
     'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' \
     > "$MIGRATION_DIR/itemize-postgres.dump"
   test -s "$MIGRATION_DIR/itemize-postgres.dump"
   ```

4. Fail closed if the migration target already exists. Do not delete, reuse, or
   merge an existing volume: stop and investigate it. Only create and populate
   a confirmed-absent target. The copy sets ownership for the container's
   non-root UID/GID and does not delete the staged source.

   ```bash
   if docker volume inspect itemize-media >/dev/null 2>&1; then
     echo 'Refusing migration: itemize-media already exists' >&2
     exit 1
   fi
   MIGRATION_ID="$(basename "$MIGRATION_DIR")"
   export MIGRATION_ID
   docker volume create \
     --label "itemize.migration=$MIGRATION_ID" \
     itemize-media
   test "$(docker volume inspect itemize-media \
     --format '{{index .Labels "itemize.migration"}}')" = "$MIGRATION_ID" || {
       echo 'Refusing migration: target volume was not freshly created' >&2
       exit 1
     }
   docker run --rm --user 0:0 \
     --entrypoint /bin/sh \
     -v "$MIGRATION_DIR/media-data:/source:ro" \
     -v itemize-media:/target \
     "$ORIGINAL_IMAGE_ID" \
     -c 'cp -a /source/. /target/ && chown -R 1001:1001 /target'
   ```

5. Set the volume to verify, then verify layout, ownership, file count, and file
   checksums before recreating the app. Run the checksum helper as root so it can
   read the owner-only source, then separately prove the application UID can
   traverse and read every target directory and file. Both commands must exit
   successfully. This parameterized block is also used for rollback.

   ```bash
   VERIFY_VOLUME=itemize-media
   export VERIFY_VOLUME
   docker run --rm --user 0:0 \
     --entrypoint /bin/sh \
     -v "$MIGRATION_DIR/media-data:/source:ro" \
     -v "$VERIFY_VOLUME:/target:ro" \
     "$ORIGINAL_IMAGE_ID" \
     -c 'set -eu
         test -d /target/images
         test "$(stat -c %u:%g /target)" = 1001:1001
         test "$(find /source/images -type f | wc -l)" = "$(find /target/images -type f | wc -l)"
         (cd /source && find images -type f -exec sha256sum {} \; | sort) >/tmp/source.sha256
         (cd /target && find images -type f -exec sha256sum {} \; | sort) >/tmp/target.sha256
         diff -u /tmp/source.sha256 /tmp/target.sha256'

   docker run --rm --user 1001:1001 \
     --entrypoint /bin/sh \
     -v "$VERIFY_VOLUME:/target:ro" \
     "$ORIGINAL_IMAGE_ID" \
     -c 'set -eu
         test -r /target/images
         blocked="$(find /target/images -type d ! -exec test -x {} \; -print)"
         test -z "$blocked" || {
           printf "Untraversable directories:\n%s\n" "$blocked" >&2
           exit 1
         }
         blocked="$(find /target/images -type f ! -exec test -r {} \; -print)"
         test -z "$blocked" || {
           printf "Unreadable files:\n%s\n" "$blocked" >&2
           exit 1
         }'
   ```

6. Deliberately recreate the app with the updated Compose file, then check
   several pre-existing image URLs and an upload before ending maintenance.
   Compose identifies containers by project/service labels and may replace the
   old container even if it was renamed, so the verified media/database backups,
   exported image, and configuration record are the rollback guarantee. Keep
   them until the deployment has been observed long enough to satisfy your
   recovery policy.

   ```bash
   docker compose -f docker-compose.prod.yml up -d itemize-stack
   docker inspect itemize-stack \
     --format '{{range .Mounts}}{{if eq .Destination "/app/data"}}{{.Name}} -> {{.Destination}}{{end}}{{end}}'
   ```

### Rollback

Stop writes before rollback. Do not merge files from different points in time or
restore media independently from a database that has changed. Use the protected
container-inspect record to reproduce the original environment, network, and
labels, and use the recorded image ID to verify the restored application image.
If the original image is no longer local, load the exported copy:

```bash
docker image inspect "$(cat "$MIGRATION_DIR/original-image-id")" >/dev/null 2>&1 ||
  docker image load --input "$MIGRATION_DIR/original-image.tar"
docker image inspect "$(cat "$MIGRATION_DIR/original-image-id")" >/dev/null
```

If the database has not changed since the original app was stopped, the verified
`itemize-media` volume and existing database remain a matching pair:

```bash
ROLLBACK_VOLUME=itemize-media
export ROLLBACK_VOLUME
```

If the database changed or migrations ran, first stop the app and restore the
saved PostgreSQL dump according to the database provider's procedure. Create a
new, uniquely named rollback volume and copy the matching staged media into it;
fail if that target already exists. Point a reviewed Compose override at both
the recorded original image and the new rollback volume. Do not empty or
overwrite `itemize-media`.

```bash
ROLLBACK_ID="$MIGRATION_ID-$(date +%Y%m%d%H%M%S)"
ROLLBACK_VOLUME="itemize-media-rollback-$ROLLBACK_ID"
export ROLLBACK_ID
export ROLLBACK_VOLUME
if docker volume inspect "$ROLLBACK_VOLUME" >/dev/null 2>&1; then
  echo "Refusing rollback: $ROLLBACK_VOLUME already exists" >&2
  exit 1
fi
docker volume create \
  --label "itemize.rollback=$ROLLBACK_ID" \
  "$ROLLBACK_VOLUME"
test "$(docker volume inspect "$ROLLBACK_VOLUME" \
  --format '{{index .Labels "itemize.rollback"}}')" = "$ROLLBACK_ID" || {
    echo 'Refusing rollback: target volume was not freshly created' >&2
    exit 1
  }
docker run --rm --user 0:0 \
  --entrypoint /bin/sh \
  -v "$MIGRATION_DIR/media-data:/source:ro" \
  -v "$ROLLBACK_VOLUME:/target" \
  "$ORIGINAL_IMAGE_ID" \
  -c 'cp -a /source/. /target/ && chown -R 1001:1001 /target'
```

For either path, create a protected override using the recorded immutable image
ID and selected matching media volume. Validate it and review the rendered
configuration against `original-container-inspect.json` before proceeding:

```bash
ORIGINAL_IMAGE_ID="$(cat "$MIGRATION_DIR/original-image-id")"
export ORIGINAL_IMAGE_ID
cat > "$MIGRATION_DIR/rollback.compose.yml" <<EOF
services:
  itemize-stack:
    image: ${ORIGINAL_IMAGE_ID}

volumes:
  itemize-media:
    name: ${ROLLBACK_VOLUME}
EOF
chmod 600 "$MIGRATION_DIR/rollback.compose.yml"
docker compose \
  -f docker-compose.prod.yml \
  -f "$MIGRATION_DIR/rollback.compose.yml" \
  config --quiet
docker compose \
  -f docker-compose.prod.yml \
  -f "$MIGRATION_DIR/rollback.compose.yml" \
  config > "$MIGRATION_DIR/rollback-effective.compose.yml"
chmod 600 "$MIGRATION_DIR/rollback-effective.compose.yml"
```

After restoring the matching database, set `VERIFY_VOLUME` to the selected
rollback volume and repeat the complete parameterized verification block in
step 5 **before** starting the app:

```bash
VERIFY_VOLUME="$ROLLBACK_VOLUME"
export VERIFY_VOLUME
# Repeat both docker run verification commands from step 5 here.
```

Only after that verification succeeds, start with both Compose files. Once the
app is running, check existing image URLs and a new upload; do not compare the
snapshot checksums after writes resume.

```bash
docker compose \
  -f docker-compose.prod.yml \
  -f "$MIGRATION_DIR/rollback.compose.yml" \
  up -d itemize-stack
```

Retain the failed container, failed volume, rollback volume, database dump,
image archive, inspect records, and original staged media until recovery is
verified. Never restore files against a mismatched database state.

### Backup scope

A complete backup must capture both PostgreSQL and the `itemize-media` volume
from a consistent, quiesced point in time, and restoration tests must verify
both together. The automated Azure backup does this for the bundled production
PostgreSQL container. The workspace ZIP export omits photos, so it is not a
complete database-and-media backup and cannot replace the Azure archive.
