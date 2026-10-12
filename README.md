# Itemize Stack

Itemize is a workspace-scoped personal inventory application for items,
categories, locations, tags, nested containment, and images. This repository
ties together the GraphQL backend, the React web client, and the native iOS
client (Git submodules), local development orchestration, and the unified
production image.

## Repository structure

| Path | Contents |
| --- | --- |
| `itemize-graphql/` | Backend: Fastify, Mercurius, Drizzle, PostgreSQL, Better Auth |
| `itemize-web/` | Frontend: React, Vite, TanStack Router and Query |
| `itemize-iOS/` | Native iOS client (SwiftUI); in specification for web feature parity |
| `dev.sh`, `gateway/` | Local development orchestration and nginx proxy |
| `Dockerfile`, `docker/`, `docker-compose.prod.yml` | Unified production image and deployment |
| `scripts/` | Proxy, quality-check, backup, and maintenance scripts |
| `docs/` | Deployment, backups, feature behavior, and product context |

The submodules have independent histories, dependencies, and lockfiles; there is
no root `package.json`.

## Documentation map

Each topic has one owner. Link to it instead of repeating it.

| Topic | Document |
| --- | --- |
| Development setup | This README |
| Agent working rules and quality-check commands | [AGENTS.md](AGENTS.md) |
| Production deployment, upgrades, rollback, troubleshooting | [docs/deployment.md](docs/deployment.md) |
| Backups and restore | [docs/azure-backups.md](docs/azure-backups.md) |
| User-visible feature behavior | [docs/features.md](docs/features.md) |
| Product, design, and brand intent | [docs/context/](docs/context/) |
| Backend commands, environment, tests, migrations | [itemize-graphql/README.md](itemize-graphql/README.md) |
| Backend data-access conventions | [itemize-graphql/src/repo/README.md](itemize-graphql/src/repo/README.md) |
| Frontend commands and checks | [itemize-web/README.md](itemize-web/README.md) |
| Frontend data-layer conventions | [itemize-web/src/hooks/README.md](itemize-web/src/hooks/README.md) |
| iOS client, parity spec, and work packages | [itemize-iOS/README.md](itemize-iOS/README.md) |
| Development proxy | [gateway/README.md](gateway/README.md) |
| Scripts | [scripts/README.md](scripts/README.md) |
| Known technical debt | [docs/tech-debt-audit.md](docs/tech-debt-audit.md) |

## Development setup

### Prerequisites

- Node.js 24 LTS (use the latest 24.x patch; production builds pin 24.21.0)
- pnpm 10.34.5 (pinned in both packages and the production image)
- Docker with Compose v2 (for PostgreSQL)
- nginx (for the development proxy)

Create `itemize-graphql/.env` first; see
[Local Development](itemize-graphql/README.md#local-development) in the backend
README.

### Quick start

```bash
pnpm --dir itemize-graphql install
pnpm --dir itemize-web install

./dev.sh            # PostgreSQL, migrations, API, Vite, codegen watcher, proxy
./dev.sh -v         # same, streaming logs instead of writing to logs/
./dev.sh --seed     # also populate local UI development fixtures
```

Open http://localhost:9090. The API listens on port 3000 and Vite on 5173; the
nginx proxy puts both behind one origin so auth cookies stay same-origin. Ctrl+C
stops the application processes and proxy; PostgreSQL keeps running. To stop it:
`docker compose -f docker-compose.dev-postgres.yml down`.

`./dev.sh --reset-db` drops and recreates the development database and destroys
all of its data before starting the full stack. Development data is disposable,
but resets are always opt-in; normal startup and seeding preserve existing data.

To wipe the database, recreate PostgreSQL, and apply migrations **without**
seeding or starting the API, web client, codegen watcher, or proxy:

```bash
# Stop any running dev.sh session first.
./dev.sh --reset-db-only
./dev.sh --seed          # when ready to reseed and start the application
```

Both reset options remove only the development Compose database volume; uploaded
media files on disk are left untouched. Neither option can be combined with
`--seed`.

### Development fixtures

`./dev.sh --seed` (or `pnpm --dir itemize-graphql db:seed:dev` with the database
running) fills the local database with deterministic data through the real auth,
GraphQL, and mutation paths. Sign in as `ui-dev@itemize.test` /
`Itemize-Local-UI-Only!`. The data includes a populated **Home Workshop** and an
**Empty Workspace**.

Re-running the seed repairs missing fixture records without duplicating them.
`pnpm --dir itemize-graphql db:seed:dev -- --refresh` restores fixture-owned
records to their baseline without resetting the database or deleting your own
records. The seed refuses production, remote, or ambiguous database targets.
Never copy fixture credentials or data into production. See
[scripts/dev-fixtures/README.md](itemize-graphql/scripts/dev-fixtures/README.md).

### Manual setup (alternative)

```bash
docker compose -f docker-compose.dev-postgres.yml up -d       # PostgreSQL
(cd itemize-graphql && DATABASE_URL="postgresql://itemize:itemize@localhost:5432/itemize" pnpm dev)
(cd itemize-web && pnpm dev)                                  # Vite on 5173
./scripts/dev-proxy.sh start                                  # nginx on 9090
```

Run each command in its own terminal.

## Quality checks

Checks run manually; there are no git hooks, and GitHub Actions only builds the
image. Run `pnpm check` in each changed package, or `scripts/check.sh` for
everything (both packages' tests, the PostgreSQL suites, and the GraphQL schema
drift check). The full command list is in
[AGENTS.md](AGENTS.md#local-quality-gates).

## Production

Production runs one container that serves the API and the built SPA behind
Traefik, plus PostgreSQL. Follow [docs/deployment.md](docs/deployment.md) for
installation, updates, image tags, and rollback. Uploaded media and the
database must always be backed up and restored together.
