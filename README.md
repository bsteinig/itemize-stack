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

- Node.js 24 LTS (use the latest 24.x patch; production builds pin 24.21.0)
- pnpm 10.34.5 (pinned in both application packages and the production image)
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

# Explicitly populate local UI development fixtures before starting services
./dev.sh --seed
```

This will:
1. Start a PostgreSQL container (if not already running)
2. Start the GraphQL backend with hot reload
3. Start the frontend with hot reload
4. Start the nginx proxy

Access the app at: http://localhost:9090

### Local UI development fixtures

The development fixture workflow populates a migrated local PostgreSQL database
with deterministic, interconnected inventory data. It uses the real Better Auth,
GraphQL, workspace, permission, metadata, history, image, and mutation paths; the
frontend does not switch to mocks or fixture-specific runtime behavior.

Run the seed directly when the development database is already available:

```bash
pnpm --dir itemize-graphql db:seed:dev
```

Or pass `--seed` to `dev.sh` to run it after PostgreSQL is healthy and migrations
have completed:

```bash
./dev.sh --seed
```

Sign in at http://localhost:9090 with:

| Field | Development fixture value |
| --- | --- |
| Email | `ui-dev@itemize.test` |
| Password | `Itemize-Local-UI-Only!` |

The fixture includes a populated **Home Workshop** workspace and an **Empty
Workspace** for real empty-state and workspace-switching coverage. Re-running
the ordinary seed creates or repairs missing fixture records without duplicating
them and preserves existing fixture edits and unrelated local data.

To restore only the records and relationships owned by the fixture manifest to
their documented baseline, use:

```bash
pnpm --dir itemize-graphql db:seed:dev -- --refresh
```

Refresh does not reset the database or delete developer-created records, even
when they live in a fixture workspace. The command refuses production,
non-development, remote, ambiguous, or overridden database targets before
writing, and prints only a credential-free target summary. Fixture credentials
and data are strictly for local development and must never be copied into a
production database.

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

## Mobile checkout and return reminders

Items can be checked out from the phone inventory list, item details, or the
quick-edit drawer. **Checked out** shows your active checkouts or the whole
workspace. Checkout applies to the whole item record, not part of its quantity
or its contents, and does not change location, containment, or missing/found
status. Owners and workspace admins can check out; the checkout user and admins
can return or change the expected return time. Viewers cannot change custody.

Return dates are optional. Dates entered on a phone use its local time zone and
are stored as UTC instants. Reminders require an explicit selection and a return
time. The durable **Notifications** page is separate from the transient activity
inbox: reminders survive reloads and server restarts. Returning, rescheduling,
reading a reminder, or losing workspace access prevents pending push delivery
when the worker next revalidates it. Push is best-effort, not an alarm or
guaranteed delivery service.

Itemize is an **online-first PWA**: install it from your browser, or on iPhone
and iPad use **Share → Add to Home Screen**. Installation does not grant
notification permission. iOS/iPadOS Web Push requires version 16.4 or later and
opening the installed Home Screen app before enabling notifications. HTTPS is
required outside localhost; a phone visiting a LAN HTTP address cannot use these
capabilities. Offline navigation shows a reconnect screen. The service worker
does not cache authenticated pages, inventory, media, or API responses, and
offline edits are not queued. An available update waits for explicit reload
confirmation.

Reminders default off. See [push configuration](docs/deployment.md#return-reminders-and-web-push)
for server enablement and VAPID key handling. Workspace exports use format 1.3
to preserve checkout history; imports assign checkout actors to the importing
user and never import notification schedules or device subscriptions.

Daily/weekly inventory digests, offline mutations, lending to non-users, and
automatic checkout of container contents remain follow-on work.

Checkout integration tests require an already migrated, isolated PostgreSQL
database on localhost whose name ends in `_verify`:

```bash
TEST_POSTGRES_URL="<isolated PostgreSQL connection string>" \
  pnpm --dir itemize-graphql exec vitest run tests/integration/postgres/checkouts.test.ts

pnpm --dir itemize-web exec vitest run \
  src/components/items/checkout-control.test.tsx \
  src/components/items/mobile-inventory-list.test.tsx \
  src/hooks/items/use-checkouts.test.tsx \
  src/hooks/shared/use-return-reminders.test.ts src/lib/service-worker.test.ts
```

The PostgreSQL suite creates and removes only its own fixtures and mocks the push
provider. It covers locks, checkout concurrency, authorization, persistent jobs,
retry/cancellation, and transfer behavior that SQLite-adapted tests cannot verify.

### Authentication upgrade baseline

The client and server use Better Auth 1.7.7, with Drizzle ORM 0.45.3 and
Drizzle Kit 0.31.11 on the backend. This email/password-only upgrade needs no
new auth columns or migrations; it does not enable OAuth or MCP plugins.

Before deploying, check for ambiguous account identities using the existing
column names:

```sql
SELECT provider_id, account_id, count(*)
FROM account
GROUP BY provider_id, account_id
HAVING count(*) > 1;
```

Resolve any duplicates deliberately before cutover; do not merge different users.
Preserve `BETTER_AUTH_SECRET` and `BETTER_AUTH_URL` so existing signed sessions
remain usable. Follow the production runbook's database/media backup procedure
and retain the previous image for rollback.

The auth regression suite requires a migrated, isolated loopback database whose
name contains a `test` segment and ends in `_verify` (for example
`itemize_test_verify`). It covers signup, password login, sessions, logout, origin
checks, GraphQL workspace isolation, and REST authentication. The Vitest config
pins `CORS_ORIGIN` to `http://localhost:3000` so origin checks run against an
explicit allowlist:

```bash
TEST_POSTGRES_URL="<isolated PostgreSQL connection string>" \
  pnpm --dir itemize-graphql exec vitest run tests/integration/postgres/auth.test.ts
```

The optional `AUTH_UPGRADE_FIXTURE_PATH` points to a local JSON fixture containing
`email`, `password`, `cookie`, and `userId` from a synthetic `@example.test` account
created by the previous version against that same isolated database and auth
secret. It enables the pre-upgrade password/session continuity test; without it,
that test is skipped. Never use real user credentials or commit the fixture.

## Quality Checks

Checks run manually. `pnpm check` (format, lint, typecheck) and `pnpm verify`
(adds tests, including the backend PostgreSQL suites in a throwaway Docker
container) are available in each submodule. `scripts/check-schema-drift.sh`
confirms `itemize-web`'s generated GraphQL artifacts match the backend schema,
and `scripts/check.sh` runs everything. See
[AGENTS.md](AGENTS.md#local-quality-gates).

GitHub Actions only builds the unified image
([workflow](.github/workflows/ci-cd.yml)): amd64 for pull requests and publishing
on `main` and version tags. The usual `latest`, branch, version, and SHA tags
contain Linux amd64 images for x86_64 deployments.

ARM64 builds are optional: run **Build and Publish ARM64 Docker Image** manually
in GitHub Actions, or use `gh workflow run build-arm64.yml --ref main`.
This [workflow](.github/workflows/build-arm64.yml) uses a native ARM runner and
publishes separate `-arm64` tags (for example `latest-arm64`, `main-arm64`, and
`sha-<commit>-arm64`), never replacing the amd64 tags. Each architecture has its
own GitHub Actions layer cache. The first build with new cache scopes is cold;
subsequent builds reuse unchanged dependency and build layers.

## Production Deployment

The canonical, current production runbook is
[`docs/deployment.md`](docs/deployment.md). It covers the unified
`ghcr.io/bsteinig/itemize-stack` image, Traefik shared-network setup,
PostgreSQL and media volumes, first deployment, upgrades, external databases,
backups, and rollback.

Production runs a **single unified app container** (`ghcr.io/bsteinig/itemize-stack`) behind Traefik. The Fastify server handles the API and also serves the built SPA (with an `index.html` fallback for client-side routes) — there is no nginx anywhere in the production stack.

- Same-origin frontend and API (no separate frontend URL or container)
- Two containers total: the app and PostgreSQL
- TLS termination and host routing handled by Traefik
- Bundled PostgreSQL for easy self-hosting

**Existing installations:** Before pulling and recreating containers, read
[Updating an existing installation](#updating-an-existing-installation) and
[Persistent Media and Backups](#persistent-media-and-backups). Preserve the
current database, media, credentials, and Compose project name.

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

Run production commands from the stack repository root, explicitly selecting
`docker-compose.prod.yml`. Docker and the Compose v2 plugin are required;
Node.js, pnpm, and nginx are not needed on the host when using the published image.
Keep `scripts/postgres/` alongside the Compose file: it is mounted into PostgreSQL
to initialize search extensions on a new database.

For a **new installation only**, copy the environment template and restrict its
permissions. Do not overwrite an existing `.env`:

```bash
cp .env.example .env
chmod 600 .env
openssl rand -hex 32
openssl rand -hex 32
```

Put the first generated value in `BETTER_AUTH_SECRET` and the second in
`POSTGRES_PASSWORD`. Replace both placeholders before starting the stack.
Hex passwords avoid URL-encoding issues in Compose's generated database URL.
Never reuse the template values or Compose's insecure fallback credentials.
If an older template's populated credentials were used for a live deployment,
plan a rotation; changing `POSTGRES_PASSWORD` in `.env` alone does not change
the password stored in an existing PostgreSQL volume.

Compose reads these variables from the root `.env` or exported shell environment:

| Variable | Compose fallback | Description |
|----------|---------|-------------|
| `DATABASE_URL` | (built from below) | Full connection string (overrides individual vars) |
| `POSTGRES_USER` | `itemize` | Database user (for bundled Postgres) |
| `POSTGRES_PASSWORD` | `itemize` (unsafe) | Set a unique password before initializing bundled Postgres |
| `POSTGRES_DB` | `itemize` | Database name (for bundled Postgres) |
| `BETTER_AUTH_SECRET` | (insecure placeholder) | Set a unique authentication secret of at least 32 characters |
| `BETTER_AUTH_URL` | `https://itemize.oceanus.sh` | Public HTTPS origin shared by the app and API |
| `ENABLE_GRAPHIQL` | `false` | Expose the GraphiQL UI at `/graphiql` |
| `IMAGE_INGESTION_ENABLED` | `false` | Explicitly enables image ingestion when set to `true` |
| `GOOGLE_API_KEY` | empty | Google API credential required when image ingestion is enabled |
| `GOOGLE_AI_MODEL` | `gemini-3.5-flash-lite` | Low-cost extraction model; optionally set `gemini-3.8-flash` for higher-quality evaluation |

The following values are **fixed in the base Compose file or image**, not
overridden merely by adding them to `.env`:

| Setting | Current value | How to customize |
|---------|---------------|------------------|
| `CORS_ORIGIN` | `https://itemize.oceanus.sh` | Set the app service's `environment` in a Compose override; keep it aligned with the public origin |
| `NODE_ENV`, `HOST`, `PORT`, `LOG_LEVEL` | `production`, `0.0.0.0`, `4000`, `info` | Override the app service's `environment` if needed; port changes also require updating Traefik |
| `IMAGE_STORAGE_PATH` | `/app/data/images` | Keep the default unless also adapting the persistent mount and backup paths |
| `STATIC_ROOT` | `/app/public` (image) | Leave unchanged for the bundled React frontend |
| Traefik host / entrypoint / certificate resolver | `itemize.oceanus.sh` / `https` / `cloudflare` | Override labels to match your existing Traefik configuration |

Image ingestion is fail-closed and disabled by default. To activate it, set both
values in the root `.env`:

```dotenv
IMAGE_INGESTION_ENABLED=true
GOOGLE_API_KEY=replace-with-an-operator-supplied-key
GOOGLE_AI_MODEL=gemini-3.5-flash-lite
```

The base Compose file passes these values to the app container, so no local
override is needed and the key must not be embedded in Compose YAML or committed.
When `IMAGE_INGESTION_ENABLED=true` but `GOOGLE_API_KEY` is empty, application
startup fails with a configuration error instead of serving ingestion requests
in a partially configured state.

`gemini-3.5-flash-lite` is the default because Google positions it for
low-cost multimodal data extraction. If representative inventory photos do not
meet the required identification or bounding-box quality, set
`GOOGLE_AI_MODEL=gemini-3.8-flash` and compare results before adopting the more
expensive model.

After signing in to the deployed application, verify the authenticated
capability endpoint from that page's browser developer console:

```js
await fetch("/api/ingest/capability").then(async (response) => ({
  status: response.status,
  body: await response.json(),
}));
```

A successful request returns status `200` and a body shaped as
`{ enabled, ready, reasons }`. For an active deployment, both booleans must be
`true` and `reasons` must be empty. A `401` response means the request did not
include the signed-in session.

"Check with photo" (reconciling a location or container against one photo) uses
the same ingestion configuration and capability check; no additional setting is
required.

Printed scan labels encode the browser origin at print time followed by
`/t/<code>`, for example `https://itemize.oceanus.sh/t/QTGRXSXA`. Keep the
public origin stable, or reprint labels after changing it. Scan codes are stored
in the database, so they survive backups and restores together with the items
and locations they identify.

### Connect your existing Traefik

The base Compose file creates a private stack network; it does not attach
Traefik automatically. Traefik must be able to discover the app's Docker labels
and reach port `4000` over a shared Docker network. Neither the app port nor
PostgreSQL needs to be published on the host.

For Traefik running on the same Docker host, create `docker-compose.local.yml`
with the following override. Set `networks.traefik.name` and the
`traefik.docker.network` label to the actual existing Docker network name,
replace the hostname in all three places, and use your configured entrypoint
and certificate resolver. The example uses
the current deployment's hostname and label defaults; it does not create or
configure Traefik itself.

```yaml
services:
  itemize-stack:
    networks:
      - traefik
    environment:
      BETTER_AUTH_URL: https://itemize.oceanus.sh
      CORS_ORIGIN: https://itemize.oceanus.sh
    labels:
      traefik.docker.network: traefik
      traefik.http.routers.itemize.rule: Host(`itemize.oceanus.sh`)
      traefik.http.routers.itemize.entryPoints: https
      traefik.http.routers.itemize.tls.certresolver: cloudflare

networks:
  traefik:
    external: true
    name: traefik
```

Here `traefik` under `networks` is a Compose key; `name` and the
`traefik.docker.network` label must match the actual Docker network name.
Compose merges this with the app's existing `itemize-network` attachment, keeping
database connectivity. PostgreSQL stays on `itemize-network` only. The explicit
network label tells Traefik which of the app's two networks to use.

Point DNS for your hostname at the Traefik host. Keep `BETTER_AUTH_URL`,
`CORS_ORIGIN`, and the Traefik host rule consistent. Values in the override's
`environment` take precedence over those configured in the base Compose file,
including `BETTER_AUTH_URL` from `.env`.

**All commands below include this local override.** If Traefik already shares
the base stack network and no override is needed, omit
`-f docker-compose.local.yml` from every command. If you use a differently named
override, substitute it consistently, including during migration and rollback.

### Start a new installation

After configuring credentials, DNS, and Traefik networking:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml config --quiet
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml pull
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml ps
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml logs --tail=100 itemize-stack
```

`config --quiet` checks Compose syntax, not credential strength, network
existence, or whether Traefik has the named entrypoint and resolver.

If GHCR denies the pull because the image is private, authenticate with
`docker login ghcr.io` using an account/token with permission to read the package.
There is no deployment helper script that performs this for you.

The app entrypoint runs database migrations before starting Fastify. Check logs
for successful startup, then open the public HTTPS URL and verify sign-in,
a page refresh on a nested route, and an image upload. Confirm the media mount
as described under [New installations](#new-installations). A successful
`/health` response alone does not prove database access or storage is working.

### Updating an existing installation

Keep the original Compose project name (`-p` or `COMPOSE_PROJECT_NAME`, if used)
and database volume mapping. Changing the project name or deployment directory
can select a new, empty `postgres-data` volume. Do not run `down -v` during an
upgrade.

Before updating, stop application writes and preserve a matching database/media
backup, current configuration, and the old image for rollback. Migrations run
automatically on startup, so reverting only the image may not be sufficient.
If images are still in the old container's writable layer, complete the
[existing-installation media migration](#existing-installations) before
recreating it.

Once backups and storage migration are complete, and your override has been
reviewed against the current configuration:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml config --quiet
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml pull itemize-stack
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d --no-deps itemize-stack
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml logs --tail=100 itemize-stack
```

This assumes the existing PostgreSQL service is still running and healthy.
The explicit pull fetches the current `latest` image; `up -d` alone can reuse a
cached image. `--no-deps` leaves PostgreSQL untouched for an app-only update.
For controlled releases, set the app's `image` to a published immutable digest
in your override instead of tracking `latest`.

Verify sign-in, inventory queries, existing images, a new upload, and refreshing
a nested frontend URL before ending maintenance. Retain the backups until the
deployment and recovery path are confirmed.

### Using an External Database

Set `DATABASE_URL` in `.env` to the provider's PostgreSQL connection string,
including any required TLS options, before following the same deployment steps.
Provision the database and required `pg_trgm` extension with your provider;
the bundled initialization scripts do not run against an external database.
The app's database role must be able to apply migrations.

Setting `DATABASE_URL` only redirects the app's connection: the bundled
PostgreSQL container and health dependency remain in Compose and still start.
It does not migrate existing data or automatically remove the bundled service.
Use the provider's backup/restore procedure in place of the bundled-database
commands below.

## Database Migrations

Production containers run `pnpm db:migrate` in the entrypoint on every startup
and do not start Fastify if migrations fail. Do not generate migrations as part
of deployment; the published image already contains them.

For schema development, migrations are managed with Drizzle Kit. Export
`DATABASE_URL` for the intended development database in the shell first;
`drizzle.config.ts` reads it directly rather than loading `.env`:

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
   Keep PostgreSQL running. Include the same local override and Compose project
   name used for the deployment (see [Traefik setup](#connect-your-existing-traefik)).
   Compose identifies containers by project/service labels and may replace the
   old container even if it was renamed, so the verified media/database backups,
   exported image, and configuration record are the rollback guarantee. Keep
   them until the deployment has been observed long enough to satisfy your
   recovery policy.

   ```bash
   docker compose -f docker-compose.prod.yml -f docker-compose.local.yml config --quiet
   docker compose -f docker-compose.prod.yml -f docker-compose.local.yml pull itemize-stack
   docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d --no-deps itemize-stack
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
  -f docker-compose.local.yml \
  -f "$MIGRATION_DIR/rollback.compose.yml" \
  config --quiet
docker compose \
  -f docker-compose.prod.yml \
  -f docker-compose.local.yml \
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

Only after that verification succeeds, start with the same deployment Compose
files plus the rollback override, keeping PostgreSQL running. Once the app is
running, check existing image URLs and a new upload; do not compare the snapshot
checksums after writes resume.

```bash
docker compose \
  -f docker-compose.prod.yml \
  -f docker-compose.local.yml \
  -f "$MIGRATION_DIR/rollback.compose.yml" \
  up -d --no-deps itemize-stack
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
