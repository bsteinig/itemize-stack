# Production deployment

This is the canonical production deployment guide for Itemize. It describes the
current unified image, persistent storage, Traefik integration, upgrades, and
backup expectations represented by the root `Dockerfile` and
`docker-compose.prod.yml`.

## Current architecture

Production uses one application image:

```text
Internet -> Traefik (HTTPS) -> itemize-stack:4000 -> PostgreSQL
                                  |
                                  +-> /graphql, /api/*, /health, /ready, /metrics
                                  +-> React SPA and client-side route fallback
```

- `ghcr.io/bsteinig/itemize-stack` contains the Fastify API and built React SPA.
- Fastify serves the API, static assets, and SPA route fallback from port `4000`.
- Traefik performs TLS termination, host routing, and response compression.
- Production does not use the nginx configuration under `gateway/`; that is
  only the local development proxy.
- PostgreSQL and the app communicate over the private `itemize-network`.
- Uploaded images persist in the Docker volume named `itemize-media`.

The GitHub Actions workflow in `.github/workflows/ci-cd.yml` builds Linux
AMD64 images from the root `Dockerfile`. Pushes to `main` publish
`latest`, tags matching `v*.*.*` publish semantic-version tags, and every
published build also receives a commit SHA tag.

ARM64 images are built only by manually running
`.github/workflows/build-arm64.yml`. Its tags have an `-arm64` suffix, including
`latest-arm64` when run on `main`. On an ARM64 host, override the `itemize-stack`
service's image in a Compose override file to
`ghcr.io/bsteinig/itemize-stack:latest-arm64` (or another ARM64 tag); the default
`latest` tag is amd64-only.

## Host requirements

- A Linux host with Docker Engine and Docker Compose v2
- An existing Traefik deployment using the Docker provider
- A DNS record for the public hostname pointing to the Traefik host
- Access to GHCR if the package is private
- The repository checkout, including `docker-compose.prod.yml` and
  `scripts/postgres/`

Node.js, pnpm, and nginx are not required on the production host when using the
published image.

Run all commands from the repository root and explicitly select
`docker-compose.prod.yml`. Keep the same checkout directory and Compose project
name for future updates because Compose derives the bundled PostgreSQL volume
name from the project.

## Configure a new installation

Copy the environment template only for a new installation:

```bash
cp .env.example .env
chmod 600 .env
openssl rand -hex 32
openssl rand -hex 32
```

Put different generated values in `BETTER_AUTH_SECRET` and
`POSTGRES_PASSWORD`. Do not deploy with the template values or the insecure
Compose fallbacks.

Variables read from `.env`:

| Variable | Default or fallback | Purpose |
| --- | --- | --- |
| `POSTGRES_USER` | `itemize` | Bundled PostgreSQL user |
| `POSTGRES_PASSWORD` | `itemize` (unsafe) | Bundled PostgreSQL password |
| `POSTGRES_DB` | `itemize` | Bundled PostgreSQL database |
| `DATABASE_URL` | Built from the PostgreSQL variables | Optional full connection string |
| `BETTER_AUTH_SECRET` | Insecure placeholder | Authentication secret; minimum 32 characters |
| `BETTER_AUTH_URL` | `https://itemize.oceanus.sh` | Public application origin |
| `ENABLE_GRAPHIQL` | `false` | Enables `/graphiql` |
| `IMAGE_INGESTION_ENABLED` | `false` | Explicit image-ingestion enablement flag |
| `GOOGLE_API_KEY` | Empty | Google API credential required for active ingestion |
| `GOOGLE_AI_MODEL` | `gemini-3.5-flash-lite` | Low-cost extraction model; optionally set `gemini-3.8-flash` after quality evaluation |
| `RETURN_REMINDERS_ENABLED` | `false` | Enables durable return reminders and the polling worker |
| `WEB_PUSH_PUBLIC_KEY` | Empty | Public P-256 VAPID key, shared with browsers for opt-in enrollment |
| `WEB_PUSH_PRIVATE_KEY` | Empty | Secret matching VAPID key; keep only in server configuration |
| `WEB_PUSH_SUBJECT` | Empty | Administrator contact: `mailto:...` or an HTTPS URL |

Changing `POSTGRES_PASSWORD` in `.env` does not rotate the password in an
existing PostgreSQL volume. Rotate it in PostgreSQL as a separate operation.

### Return reminders and Web Push

Set `RETURN_REMINDERS_ENABLED=true` to enable in-app reminders. For delivery
with Itemize closed, also configure all three `WEB_PUSH_*` values. Generate a
VAPID pair in the backend development checkout with:

```bash
pnpm --dir itemize-graphql exec web-push generate-vapid-keys --json
```

Store the private key only in the server's protected environment or secret store,
never in frontend configuration, source control, screenshots, or logs. Keep a
stable key pair across deployments: rotating it requires devices to disable and
re-enroll notifications. A partial or mismatched configuration is rejected at
startup. Empty push settings still allow durable in-app reminders.

Use the installation's actual HTTPS origin in `BETTER_AUTH_URL`. Preserve the
same-origin SPA/API deployment, service-worker scope `/`, and `/sw.js` static
response. Users must explicitly enable notifications per device from
**Notifications**; the existing account notification preference is respected
but does not substitute for browser permission.

The worker persists reminder records and per-device delivery attempts in
PostgreSQL, polls every 30 seconds, and reclaims interrupted delivery leases.
It retries transient failures at most five times and removes subscriptions
rejected as expired. Lock-screen copy deliberately omits item names. Provider
acceptance does not prove display on the device, and a notification already
accepted cannot be recalled when an item is returned. Reminders older than seven
days are not pushed, though their in-app records remain.

Before enabling production push, verify installation and permission on a real
iOS Home Screen app and Android browser over HTTPS, including a reminder with
the app closed, return-before-send cancellation, logout/device removal, denied
permission, and expired subscriptions. Automated tests mock provider responses;
they do not establish real-device delivery.

Several values are fixed in the base Compose file and do not change merely
because they are added to `.env`:

| Setting | Base value | Customization |
| --- | --- | --- |
| `CORS_ORIGIN` | `https://itemize.oceanus.sh` | Override the app environment |
| App host and port | `0.0.0.0:4000` | Override the app environment and Traefik service port together |
| `IMAGE_STORAGE_PATH` | `/app/data/images` | Keep aligned with the persistent mount and backup process |
| Traefik host | `itemize.oceanus.sh` | Override the router rule |
| Traefik entrypoint | `https` | Override the router label |
| Traefik certificate resolver | `cloudflare` | Override the router label |

### Image ingestion

Image ingestion is disabled by default. An active production deployment
requires both of these root `.env` values:

```dotenv
IMAGE_INGESTION_ENABLED=true
GOOGLE_API_KEY=replace-with-an-operator-supplied-key
GOOGLE_AI_MODEL=gemini-3.5-flash-lite
```

`docker-compose.prod.yml` interpolates these values into the app service, so
setting them in the root `.env` is sufficient; no Compose override is required.
Keep the real key only in the protected `.env`. Do not embed it in YAML, commit
it, print it while inspecting the rendered Compose configuration, or include it
in support output.

Enablement is fail-closed. If `IMAGE_INGESTION_ENABLED=true` while
`GOOGLE_API_KEY` is empty, the app rejects its startup configuration and the
container does not become ready. Correct `.env`, then recreate the app container;
do not bypass the validation with a placeholder key.

The default `gemini-3.5-flash-lite` model is Google's stable low-cost
multimodal option for simple structured extraction. Use
`GOOGLE_AI_MODEL=gemini-3.8-flash` only after representative inventory photos
show a material quality improvement worth the higher token price. The current
integration continues to use the fully supported `generateContent` API through
the Vercel AI SDK; adopting the Interactions API is not required for this
stateless two-pass pipeline.

After signing in to the deployed application, open that page's browser
developer console and run:

```js
await fetch("/api/ingest/capability").then(async (response) => ({
  status: response.status,
  body: await response.json(),
}));
```

The authenticated `GET /api/ingest/capability` request returns status `200` with
`{ enabled, ready, reasons }`. An active, correctly configured deployment has
`enabled: true`, `ready: true`, and an empty `reasons` array. When ingestion is
intentionally disabled, the response identifies that state through the same
fields. A `401` response means the request did not carry the signed-in session.

### Image-ingestion request duration

The synchronous ingestion pipeline is expected to take 10-28 seconds. No proxy
timeout adjustment is required for the checked-in stack:

- Production adds no Traefik timeout middleware. Traefik's default response
  write timeout is `0s` (unlimited), so backend processing up to 28 seconds is
  not cut off while waiting for the response. Its 60-second request-read
  timeout applies while reading the incoming request, not after the upload has
  been received.
- The local nginx proxy does not override `proxy_read_timeout`; nginx's
  60-second default exceeds the 28-second pipeline maximum.

If a deployment adds an external load balancer, CDN, custom Traefik static
configuration, or Compose override, verify its request and upstream response
timeouts are greater than 28 seconds. A 30-second limit has too little operating
margin; use at least 60 seconds. Verify through the public HTTPS route with an
authenticated ingestion request, not by calling the app container directly.

## Connect Traefik

The base Compose file does not attach the app to an existing Traefik network.
Create `docker-compose.local.yml` on the deployment host:

```yaml
services:
  itemize-stack:
    networks:
      - traefik
    environment:
      BETTER_AUTH_URL: https://itemize.example.com
      CORS_ORIGIN: https://itemize.example.com
    labels:
      traefik.docker.network: traefik
      traefik.http.routers.itemize.rule: Host(`itemize.example.com`)
      traefik.http.routers.itemize.entryPoints: https
      traefik.http.routers.itemize.tls.certresolver: cloudflare

networks:
  traefik:
    external: true
    name: traefik
```

Replace:

- `itemize.example.com` with the public hostname in all three places;
- `traefik` with the actual external Docker network name in both places;
- `https` and `cloudflare` with the configured Traefik entrypoint and
  certificate resolver.

The app remains attached to `itemize-network` for database access. PostgreSQL
must not be attached to the public proxy network. The
`traefik.docker.network` label tells Traefik which app network to use.
Neither container publishes a host port.

Keep `BETTER_AUTH_URL`, `CORS_ORIGIN`, DNS, and the Traefik host rule aligned.
The override's environment values take precedence over `.env` and the base
Compose file.

All commands below include `docker-compose.local.yml`. Omit that argument only
if Traefik already shares the base stack network, or replace it consistently if
your override uses another name.

## Start a new installation

Validate the merged configuration before creating containers:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml config --quiet
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml pull
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml ps
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml logs --tail=100 itemize-stack
```

If GHCR rejects the pull, run `docker login ghcr.io` with an account or token
that can read the package.

At startup, the app entrypoint runs the bundled Drizzle migrations and refuses
to start if they fail. PostgreSQL initialization scripts under
`scripts/postgres/` run only when Docker initializes an empty database volume;
they provision `pg_trgm` and optional `pg_textsearch` support.

The migration history is append-only. Do not regenerate, squash, or change the
timestamp of a migration after an image containing it has been deployed.
Drizzle decides which PostgreSQL migrations to run from those timestamps, so a
rewritten baseline can be treated as new and collide with tables that the
earlier baseline already created.

Verify:

1. The public HTTPS URL loads and login works.
2. An inventory query succeeds.
3. A nested frontend URL works after a browser refresh.
4. A new image uploads and can be loaded.
5. If image ingestion is enabled, its authenticated capability response reports
   `enabled: true`, `ready: true`, and no reasons, and a representative ingestion
   completes through the public HTTPS route without a proxy timeout.
6. The persistent media mount is present:

   ```bash
   docker inspect itemize-stack \
     --format '{{range .Mounts}}{{if eq .Destination "/app/data"}}{{.Name}} -> {{.Destination}}{{end}}{{end}}'
   ```

The expected result is `itemize-media -> /app/data`. A successful `/health`
request proves liveness only; it does not prove database or media storage
functionality.

## Persistent data

The production stack has two independent persistent data stores:

| Data | Storage | Notes |
| --- | --- | --- |
| PostgreSQL | Compose-managed `postgres-data` volume | Its actual Docker name includes the Compose project unless explicitly overridden |
| Uploaded images | Explicitly named `itemize-media` volume | Mounted at `/app/data`; images are under `/app/data/images` |

The image creates `/app/data` for UID/GID `1001`. Docker initializes a new named
volume with that ownership. Do not replace it with a bind mount unless the bind
mount is writable and traversable by UID/GID `1001`.

Never run `docker compose down -v` during routine maintenance or upgrades. It
deletes Compose-managed volumes, including the bundled database.

The PostgreSQL container and image names do not preserve database state. The
`postgres-data` volume does. Recreating either container with the same Compose
project reattaches that volume by design. If startup reports that a relation
already exists, inspect the migration ledger and volume mapping before deleting
anything:

```bash
docker inspect itemize-postgres \
  --format '{{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Name}} -> {{.Destination}}{{end}}{{end}}'
docker exec itemize-postgres psql -U "${POSTGRES_USER:-itemize}" \
  -d "${POSTGRES_DB:-itemize}" \
  -c 'TABLE drizzle.__drizzle_migrations;'
```

Only remove the database volume when the installation is intentionally being
reset and its data is confirmed disposable.

### Migrating an older installation

Older app containers may have stored `/app/data` in the container's writable
layer. Recreating such a container with the new named volume hides those files.
Before the first upgrade to the persistent-media release, follow the
[existing-installation media migration](../README.md#existing-installations)
in the root README. It includes:

- quiescing writes;
- exporting the old image and effective container configuration;
- taking matching database and media backups;
- creating a new volume without overwriting an existing target;
- copying data with UID/GID `1001`;
- file-count, checksum, and readability verification; and
- a rollback procedure that keeps database and media snapshots paired.

Do not recreate the old app container until that migration and its backups have
been verified.

## Update an installation

Keep the existing:

- Compose project name (`-p` or `COMPOSE_PROJECT_NAME`, if used);
- deployment directory and Compose files;
- `.env` credentials;
- PostgreSQL volume mapping; and
- `itemize-media` volume.

Before updating, stop writes and preserve a consistent database/media backup,
the current configuration, and the current immutable image identity. Database
migrations run automatically, so rolling back only the application image may
not be sufficient.

After backups and any legacy media migration:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml config --quiet
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml pull itemize-stack
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d --no-deps itemize-stack
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml logs --tail=100 itemize-stack
```

The explicit pull is required because `up -d` can reuse a cached `latest`
image. `--no-deps` leaves the healthy PostgreSQL container untouched. For
controlled releases, override the app image with a published semantic-version
tag or immutable digest instead of tracking `latest`.

Repeat the new-installation functional checks before ending maintenance, and
retain the backup until the deployment and recovery path are confirmed.

## Backups and restore

A complete backup must capture PostgreSQL and `itemize-media` from one
quiesced point in time. Never restore one without the matching other half. The
workspace ZIP export excludes photos and is not a complete backup.

For the bundled PostgreSQL service, Itemize includes an Azure Blob backup
installer:

```bash
sudo ./scripts/install_azure.sh
```

It installs a root-owned cron job that briefly stops the app, captures the
database and media volume, restarts the app before upload, writes a SHA-256
checksum, and applies remote retention. See
[Automated Azure backups](azure-backups.md) for prerequisites, scheduling,
verification, failure behavior, and the complete restore procedure.

The Azure script does not support external PostgreSQL providers.

## External PostgreSQL

Set `DATABASE_URL` to the provider's complete PostgreSQL connection string,
including required TLS options. Provision `pg_trgm` separately because the
bundled initialization scripts do not run against external databases. The app
database role must be able to apply migrations.

Setting `DATABASE_URL` redirects only the app. The bundled PostgreSQL service
still starts and remains an app startup dependency in the base Compose file.
Use a reviewed Compose override if you need to remove that service and
dependency. Use the provider's backup and restore process instead of the
bundled Azure backup.

## Rollback

Stop writes before rollback. Restore the application image, database, and media
from a matching pre-update state; do not combine snapshots from different
times. Review the detailed [rollback runbook](../README.md#rollback) before an
upgrade that can modify either persistent store.

For future deployments, recording an immutable image digest and regularly
testing database-plus-media restores makes rollback substantially safer.

## Source-of-truth files

When this guide and implementation disagree, verify and update both:

| File | Responsibility |
| --- | --- |
| `Dockerfile` | Unified frontend/API image, runtime user, static root, and entrypoint |
| `.github/workflows/ci-cd.yml` | Multi-architecture image publication and tags |
| `docker-compose.prod.yml` | Services, environment, volumes, private network, and Traefik labels |
| `.env.example` | Operator-supplied production variables |
| `itemize-graphql/docker/entrypoint.sh` | Automatic production migration behavior |
| `scripts/postgres/` | Empty-volume PostgreSQL extension initialization |
| `docs/azure-backups.md` | Backup and restore runbook |
