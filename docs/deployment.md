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
                                  +-> /graphql, /api/*, /health, /ready
                                  +-> React SPA and client-side route fallback
```

- `ghcr.io/bsteinig/itemize-stack` contains the Fastify API and built React SPA.
- Fastify serves the API, static assets, and SPA route fallback from port `4000`.
- Traefik performs TLS termination, host routing, and response compression.
- Production does not use the nginx configuration under `gateway/`; that is
  only the local development proxy.
- PostgreSQL and the app communicate over the private `itemize-network`.
- Historical uploaded images persist in the Docker volume named `itemize-media`.
  New photo ingestion does not write originals, previews, or crops to that
  volume; preserve it for existing inventory photos and matching backups.
- The frontend is built without `VITE_API_URL`/`VITE_GRAPHQL_URL`, so it uses
  same-origin URLs. Vite's content-hashed assets are served with immutable
  one-year caching.

The GitHub Actions workflow in `.github/workflows/ci-cd.yml` only builds images;
quality checks run locally (see [docs/development.md](development.md#quality-checks)). Pull requests build Linux
AMD64 without publishing. Pushes to `main` publish `latest` and `main`, tags matching
`v*.*.*` publish semantic-version tags, and every published build also receives
a commit SHA tag.

ARM64 images are built only by manually running
`.github/workflows/build-arm64.yml` (for example
`gh workflow run build-arm64.yml --ref main`). Its tags have an `-arm64` suffix,
including `latest-arm64` when run on `main`, and never replace the AMD64 tags.
Each architecture has its own layer cache. On an ARM64 host, override the
`itemize-stack` service's image in a Compose override file to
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
Compose fallbacks. Hex passwords avoid URL-encoding issues in the database URL
that Compose builds.

Variables read from `.env`:

| Variable | Default or fallback | Purpose |
| --- | --- | --- |
| `POSTGRES_USER` | `itemize` | Bundled PostgreSQL user |
| `POSTGRES_PASSWORD` | `itemize` (unsafe) | Bundled PostgreSQL password |
| `POSTGRES_DB` | `itemize` | Bundled PostgreSQL database |
| `DATABASE_URL` | Built from the PostgreSQL variables | Optional full connection string |
| `BETTER_AUTH_SECRET` | Insecure placeholder | Authentication secret; minimum 32 characters |
| `BETTER_AUTH_URL` | `https://itemize.oceanus.sh` | Public application origin |
| `AUTH_EMAIL_PASSWORD_ENABLED` | Empty (disabled in production) | Set `true` to allow email/password sign-in and sign-up |
| `AUTH_GOOGLE_CLIENT_ID`, `AUTH_GOOGLE_CLIENT_SECRET` | Empty | Google sign-in; set both or neither |
| `AUTH_GITHUB_CLIENT_ID`, `AUTH_GITHUB_CLIENT_SECRET` | Empty | GitHub sign-in; set both or neither |
| `AUTH_OIDC_ISSUER`, `AUTH_OIDC_CLIENT_ID`, `AUTH_OIDC_CLIENT_SECRET` | Empty | Generic OpenID Connect sign-in; set all three or none |
| `AUTH_OIDC_DISPLAY_NAME` | `Single Sign-On` | Button label for the OpenID Connect provider |
| `AUTH_NATIVE_REDIRECT_URIS` | Empty (native sign-in disabled) | Comma-separated exact app callback URLs for native app sign-in; see [Native app sign-in](#native-app-sign-in) |
| `AUTH_SIGNUP_POLICY` | Empty (`allowlist` in production) | Who may create an account: `open`, `allowlist`, or `closed` |
| `AUTH_SIGNUP_ALLOWED_EMAILS` | Empty | Comma-separated emails invited under the `allowlist` policy |
| `ENABLE_GRAPHIQL` | `false` | Enables `/graphiql` |
| `IMAGE_INGESTION_ENABLED` | `false` | Explicit image-ingestion enablement flag |
| `GOOGLE_API_KEY` | Empty | Google API credential required for active ingestion |
| `GOOGLE_AI_MODEL` | `gemini-3.5-flash-lite` | Low-cost extraction model; optionally set `gemini-3.8-flash` after quality evaluation |
| `AI_MONTHLY_OPERATION_LIMIT` | `100` | Per-user monthly AI operation cap in UTC (`0` = unlimited) |
| `RETURN_REMINDERS_ENABLED` | `false` | Enables durable return reminders and the polling worker |
| `WEB_PUSH_PUBLIC_KEY` | Empty | Public P-256 VAPID key, shared with browsers for opt-in enrollment |
| `WEB_PUSH_PRIVATE_KEY` | Empty | Secret matching VAPID key; keep only in server configuration |
| `WEB_PUSH_SUBJECT` | Empty | Administrator contact: `mailto:...` or an HTTPS URL |

Changing `POSTGRES_PASSWORD` in `.env` does not rotate the password in an
existing PostgreSQL volume. Rotate it in PostgreSQL as a separate operation.

### Sign-in methods

Itemize does not send email, so production installations sign users in through
an identity provider by default. Configure at least one provider below, or set
`AUTH_EMAIL_PASSWORD_ENABLED=true`. The app refuses to start in production when
no sign-in method is enabled, and rejects a provider whose credentials are only
partly set. Password reset is not available; users who sign in with a password
cannot recover a forgotten one.

Register each provider with its callback URL under `BETTER_AUTH_URL`:

| Provider | Where to create credentials | Callback URL |
| --- | --- | --- |
| Google | Google Cloud Console, **APIs & Services > Credentials**, OAuth client ID of type **Web application** | `<BETTER_AUTH_URL>/api/auth/callback/google` |
| GitHub | GitHub **Settings > Developer settings > OAuth Apps** (a GitHub App needs read-only **Email addresses** permission) | `<BETTER_AUTH_URL>/api/auth/callback/github` |
| OpenID Connect | Your identity provider (for example Pocket ID, Authentik, Keycloak, or Authelia), as a confidential client with the `openid profile email` scopes | `<BETTER_AUTH_URL>/api/auth/callback/oidc` |

`AUTH_OIDC_ISSUER` is the issuer URL; Itemize reads
`<issuer>/.well-known/openid-configuration` and refuses to use the provider if
discovery does not publish the keys needed to verify ID tokens. Treat client
secrets like `BETTER_AUTH_SECRET`: keep them only in the protected `.env` or
secret store, never in source control, frontend configuration, or logs.

Users who sign in with a provider must have an email address. A provider
sign-in joins an existing Itemize account with the same email only when both
the provider and the existing account have verified that email; otherwise it is
refused rather than merged. Accounts created with a password are never verified,
so their users connect a provider while signed in, under **Sign-in methods**;
the provider's verified email must match their Itemize email. Display names are
copied from the provider on first sign-in (falling back to the part of the email
before `@`) and are not overwritten on later sign-ins.

### Native app sign-in

The iOS app signs in with the same Google, GitHub, or OpenID Connect providers
in a system browser session, then receives a short-lived, single-use code at its
own callback URL and exchanges it for a bearer token. To enable it, list the
app's callback in `AUTH_NATIVE_REDIRECT_URIS` and restart the app:

```env
AUTH_NATIVE_REDIRECT_URIS=itemize://auth/callback
```

Entries are comma-separated `https://` or custom-scheme URLs without a query or
fragment, and the app's `redirect_uri` must match one exactly; other start
requests fail with `400`. Native sign-in also needs at least one provider
configured above. Leave the setting empty to disable it. The protocol is
described in the private backend submodule's `itemize-graphql/README.md`
(Native app sign-in section).

If Cloudflare Access (or a similar identity-aware proxy) fronts the
installation, the browser session that the app opens carries no Access
session, so add Access **Bypass** policies for these paths:

| Path | Used by |
| --- | --- |
| `/api/auth/native/start` | Starts native sign-in and provider linking |
| `/api/auth/native/error` | Returns a failed sign-in to the app |
| `/api/auth/callback/*` | Provider callbacks (`google`, `github`, `oidc`) |

The app also calls `/api/auth/native/token`, `/api/auth/native/link`, and
`/api/auth/native/link/complete` directly, along with its other API requests,
without an Access session; those requests must reach Itemize as well.

### Who can create an account

`AUTH_SIGNUP_POLICY` controls new accounts; it never affects existing accounts,
which keep signing in normally.

| Policy | New accounts |
| --- | --- |
| `allowlist` (production default) | Only emails listed in `AUTH_SIGNUP_ALLOWED_EMAILS`, and only through an identity provider that reports the email as verified. Email/password sign-up is always refused, because Itemize cannot verify those emails. |
| `open` (default outside production) | Anyone who can reach the server, through any enabled sign-in method. |
| `closed` | None. |

With the default, a new production installation accepts no sign-ups until you
list at least one email. To invite someone, add their email to
`AUTH_SIGNUP_ALLOWED_EMAILS` (comma-separated, case-insensitive) and restart
the app container:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml up -d --no-deps itemize-stack
```

Removing an email only prevents an account from being created; it does not
disable or delete an account that already exists. Invalid entries stop the app
from starting. Rejected sign-ups get the same `signup_disabled` response
whether the email was not listed or the provider did not verify it, so the
response does not reveal who is invited. The allowlist is not shown to clients.

To add someone to a workspace, they first create their own account; a workspace
admin then adds them as a member.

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
| `CORS_ORIGIN` | `https://itemize.oceanus.sh` | Override the app environment; keep it equal to the public origin |
| App host and port | `0.0.0.0:4000` | Override the app environment and Traefik service port together |
| `NODE_ENV`, `LOG_LEVEL` | `production`, `info` | Override the app environment |
| `IMAGE_STORAGE_PATH` | `/app/data/images` | Legacy inventory-image storage; keep aligned with the persistent mount and backup process |
| `STATIC_ROOT` | `/app/public` (set in the image) | Leave unchanged; it is where the image places the built SPA |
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

"Check with photo" (comparing a location or container with one photo) uses the
same ingestion configuration and capability check; it needs no other setting.

### Photo processing and temporary review retention

New photos are handled in application memory for ingestion and regeneration,
then returned as a browser-held preview rather than written to image storage.
Ingestion readiness no longer requires a writable media directory. Preserve the
existing media mount: historical item photos remain supported and are not purged
by this change.

Non-image review records are temporary. Reviews require a creator-bound,
tab-held capability, expire after 24 hours without authorized activity, and are
deleted explicitly when finished or by background cleanup after expiry.
Unloading a browser cannot guarantee immediate cleanup. Accepted inventory and
AI usage accounting remain. See [feature behavior](features.md#photo-ingestion-details)
for the complete user-visible lifecycle and client compatibility requirements.

Do not log photo bodies, base64 previews, or `X-Itemize-Review-Key`. Keep
request/response body capture disabled in reverse proxies, tracing, crash
reporting, and monitoring. The checked-in nginx development proxy streams API
request bodies without request buffering or response caching. Production uses
Traefik, not this nginx configuration; the checked-in stack adds no body-buffering
middleware. Audit any external CDN, proxy, tracing service, host swap/crash-dump
policy, and the AI provider's retention settings separately. Application
memory-only handling is not a guarantee about those systems or a legal exemption.

Database backups can contain temporary proposal metadata until those backups
expire under their own retention policy. Record cleanup does not erase existing
backups. Historical media and its backups are also deliberately preserved.
Do not advertise an unqualified "we store no images" policy for an upgraded host.

### Per-user AI operation quotas

`AI_MONTHLY_OPERATION_LIMIT` caps each user's completed AI operations per
calendar month in UTC (resets at `00:00:00Z` on the 1st of each month). The
default is `100`; set `0` for unlimited usage.

- Each completed photo ingestion (`photo_ingest`), item regeneration
  (`proposal_regenerate`), or category property suggestion
  (`property_suggestions`) counts as `1` operation for the acting user,
  regardless of workspace.
- Failed or errored model calls do not consume an operation.
- When a user reaches their monthly allowance, further AI operations return
  `AI_QUOTA_EXCEEDED` (HTTP `429` on `/api/ingest`, or a GraphQL error with
  `extensions.code = "AI_QUOTA_EXCEEDED"`).
- To override the limit for a specific user without changing the host default,
  set `users.ai_monthly_operation_limit` in PostgreSQL (`NULL` uses
  `AI_MONTHLY_OPERATION_LIMIT`, `0` is unlimited for that user, and a positive
  integer sets a custom monthly cap).
- Signed-in users can inspect their monthly usage, remaining allowance, reset
  date, and per-feature breakdown on `/billing` (`myAiUsage`).

### Public origin and scan labels

Printed scan labels encode the browser origin at print time followed by
`/t/<code>`, for example `https://itemize.oceanus.sh/t/QTGRXSXA`. Keep the
public origin stable, or reprint labels after changing it. Scan codes are stored
in the database, so backups and restores keep them with their items and locations.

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
to start if they fail. Migrations own search extensions and indexes on both
fresh and existing databases. `scripts/postgres/init-extensions.sql` is a
comment-only compatibility stub; it no longer installs or repairs search objects.

The migration history is append-only. Do not regenerate, squash, or change the
timestamp of a migration after an image containing it has been deployed.
Drizzle decides which PostgreSQL migrations to run from those timestamps, so a
rewritten baseline can be treated as new and collide with tables that the
earlier baseline already created.

### Search installation

The bundled PostgreSQL 16 image uses full-text search and `pg_trgm`. Migrations
install required `pg_trgm` and maintain the search columns/indexes; startup does
not rely on a second initialization-script repair path.

The migration role needs database/schema creation privileges and ownership of
application objects. `pg_trgm` is a trusted extension, normally installable with
database `CREATE`, but a managed provider must also permit it. Required-extension
or unexpected permission/DDL failures stop migration rather than silently
starting a partially configured application.

Migration `0011_search_installation` removes the legacy `fts_setup_trigger` and
its `setup_bm25_on_table_create` function. If an older installation has these
objects, the migration must run with the owning superuser/DBA's authority.
Arrange this with the database administrator before deploying; do not edit
applied migration history or delete the existing database volume.

**Optional BM25.** PostgreSQL 17+ with compatible `pg_textsearch` binaries can
enable BM25 name ranking alongside the existing full-text/trigram matches.
The default PostgreSQL 16 image does not include it and remains supported.
PostgreSQL version alone is insufficient: the extension must be available,
`pg_textsearch` must be in `shared_preload_libraries`, and PostgreSQL must be
restarted after changing that setting. Extension installation requires
superuser/provider-approved rights; index creation requires table ownership.

Migrations call `public.itemize_install_optional_search()` to install/reconcile
the optional extension and all three BM25 indexes. Missing binaries or preload
leave optional installation unavailable; other permission/DDL failures are
surfaced. The function uses invoker rights, not `SECURITY DEFINER`: access to
the function does not grant extension/index privileges.

For late enablement, first provision binaries and preload configuration and
restart PostgreSQL through the installation's reviewed operational procedure.
Then run, against the intended application database as the authorized role:

```sql
SELECT public.itemize_install_optional_search();
```

A `true` result confirms installation/reconciliation succeeded; `false` means
the optional prerequisites are unavailable. Restart the application afterward
because search capability detection is cached per database handle.

**Do not remove preload while BM25 indexes remain installed.** PostgreSQL can
fail query planning even for fallback SQL in that state. Disabling BM25 requires
a DBA-managed index downgrade before removing preload, not just changing an
application setting.

For isolated verification, `pnpm --dir itemize-graphql test:postgres` exercises
the PostgreSQL 16 fallback. `pnpm --dir itemize-graphql test:postgres:bm25` builds
a reusable test image with pinned `pg_textsearch` 1.5.1 on PostgreSQL 17 and runs
fresh/upgrade, ranking, and preload checks. It requires Docker and network access
for the build; its databases/containers are disposable and do not use live data.

### Verify installation

1. The public HTTPS URL loads and login works.
2. An inventory query succeeds.
3. A nested frontend URL works after a browser refresh.
4. A new photo can be processed and reviewed in its originating tab, including
   local crops and regeneration. Accepted items have no new image attachment;
   refreshing the review URL shows that review has ended. On an upgraded host,
   verify that a historical inventory image still loads.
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
| Historical uploaded images | Explicitly named `itemize-media` volume | Mounted at `/app/data`; images are under `/app/data/images` |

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

After backups are complete:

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

### Moving existing users to identity-provider sign-in

Releases with identity-provider sign-in disable email/password sign-in in
production unless `AUTH_EMAIL_PASSWORD_ENABLED=true`. An existing installation
with neither a provider nor that setting fails to start after updating. To move
existing password users without locking anyone out:

1. Before updating, set `AUTH_EMAIL_PASSWORD_ENABLED=true` and configure the
   provider(s).
2. After updating, each existing user signs in with their password and connects
   a provider under **Sign-in methods**. The provider account must report a
   verified email that matches their Itemize email. Signing in with a provider
   before connecting it is refused for an existing email rather than linked,
   because Itemize never verified the emails of password accounts.
3. Once every user who needs access has connected a provider, remove
   `AUTH_EMAIL_PASSWORD_ENABLED` (or set it to `false`) and restart the app.

The same releases also default `AUTH_SIGNUP_POLICY` to `allowlist` in
production, so an installation that previously allowed open sign-up stops
creating accounts for unlisted emails after updating. Existing accounts are
unaffected. Set `AUTH_SIGNUP_POLICY=open` to keep the previous behavior, or list
invited emails in `AUTH_SIGNUP_ALLOWED_EMAILS`; see
[Who can create an account](#who-can-create-an-account).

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
including required TLS options. The app database role must be able to apply
migrations and install permitted required extensions, or a provider-approved
administrator must pre-provision them. See [search installation](#search-installation)
for `pg_trgm`, optional BM25, and legacy trigger ownership requirements; external
databases follow the same migration-owned path as the bundled service.

Setting `DATABASE_URL` redirects only the app. The bundled PostgreSQL service
still starts and remains an app startup dependency in the base Compose file.
Use a reviewed Compose override if you need to remove that service and
dependency. Use the provider's backup and restore process instead of the
bundled Azure backup.

## Rollback

Stop writes before rollback. Restore the application image, database, and media
from one matching pre-update state; never combine snapshots from different
times, and never restore media against a database that has changed since the
snapshot. Database migrations run on startup, so reverting only the image is not
enough once a newer image has started.

1. Record the failed image digest and keep the failed volumes until recovery is
   verified.
2. Restore PostgreSQL and `itemize-media` from the matching backup. For the
   bundled database, follow the restore procedure in
   [Automated Azure backups](azure-backups.md#restore); for an external database, use the
   provider's restore process.
3. Pin the previous image in your Compose override with its immutable digest
   (`image: ghcr.io/bsteinig/itemize-stack@sha256:...`), then
   `up -d --no-deps itemize-stack`.
4. Repeat the new-installation functional checks.

Recording each deployed image digest and regularly testing database-plus-media
restores keeps this path reliable.

## Troubleshooting

View app logs with the same Compose files and project name used for deployment:

```bash
docker compose -f docker-compose.prod.yml -f docker-compose.local.yml logs --tail=100 itemize-stack
```

- **App does not start:** check the migration output and database connectivity
  first. A failed migration prevents startup.
- **Traefik gateway error:** check the shared Docker network and the
  `traefik.docker.network` label.
- **Authentication fails:** check `BETTER_AUTH_URL`, `CORS_ORIGIN`, and that
  `BETTER_AUTH_SECRET` was preserved.
- **Uploads fail:** the image runs as UID/GID `1001`; the media volume must be
  writable by that user. Preserve existing files before changing ownership or
  mounts.

`/health` only proves the process responds. The current `/ready` handler does not
query the database, so verify a real inventory query and an upload before
declaring a deployment healthy.

## Source-of-truth files

When this guide and implementation disagree, verify and update both:

| File | Responsibility |
| --- | --- |
| `Dockerfile` | Unified frontend/API image, runtime user, static root, and entrypoint |
| `.github/workflows/ci-cd.yml` | Multi-architecture image publication and tags |
| `docker-compose.prod.yml` | Services, environment, volumes, private network, and Traefik labels |
| `.env.example` | Operator-supplied production variables |
| `docker/entrypoint.sh` | Automatic production migration behavior |
| `scripts/postgres/` | Empty-volume PostgreSQL extension initialization |
| `docs/azure-backups.md` | Backup and restore runbook |
