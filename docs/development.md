# Local Development Runbook

This runbook covers local setup, development scripts, fixtures, quality gates,
and issue tracking for contributors with access to the Itemize submodules.

> **Private submodules:** `itemize-graphql/`, `itemize-web/`, and
> `itemize-iOS/` are private Git submodules during active development toward
> V1.0. Building or running the local development stack requires Git access to
> those repositories.

## Repository structure

| Path | Contents |
| --- | --- |
| `itemize-graphql/` | Backend (private submodule): Fastify, Mercurius, Drizzle, PostgreSQL, Better Auth |
| `itemize-web/` | Frontend (private submodule): React, Vite, TanStack Router and Query |
| `itemize-iOS/` | Native iOS client (private submodule, SwiftUI); in specification for web feature parity |
| `dev.sh`, `gateway/` | Local development orchestration and nginx proxy |
| `Dockerfile`, `docker/`, `docker-compose.prod.yml` | Unified production image and deployment |
| `scripts/` | Proxy, quality-check, backup, and maintenance scripts |
| `docs/` | Deployment, backups, feature behavior, development runbook, and product context |

The submodules have independent histories, dependencies, and lockfiles; there is
no root `package.json`.

## Prerequisites

- Node.js 24 LTS (use the latest 24.x patch; production builds pin 24.21.0)
- pnpm 10.34.5 (pinned in both packages and the production image)
- Docker with Compose v2 (for PostgreSQL)
- nginx (for the development proxy)

Create `itemize-graphql/.env` first; see the Local Development section in the
private `itemize-graphql/README.md` submodule.

## Quick start

```bash
pnpm --dir itemize-graphql install
pnpm --dir itemize-web install

./dev.sh            # PostgreSQL, migrations, API, Vite, codegen watcher, proxy
./dev.sh -v         # same, streaming logs instead of writing to logs/
./dev.sh --lan      # allow phones and other devices on the local network
./dev.sh --seed     # also populate local UI development fixtures
```

Open http://localhost:9090. The API listens on port 3000 and Vite on 5173; the
nginx proxy puts both behind one origin so auth cookies stay same-origin. Ctrl+C
stops the application processes and proxy; PostgreSQL keeps running. To stop it:
`docker compose -f docker-compose.dev-postgres.yml down`.

## Testing on phones and other devices

Stop the existing dev session (and any standalone dev proxy) before running
`./dev.sh --lan`. Startup prints a URL such as `http://192.168.1.20:9090`;
open that URL on a device on the same network. For a native client, use that
origin with `/graphql` and `/api/auth` for the API and authentication endpoints.
If auto-detection selects a VPN or another adapter, specify the computer's
Wi-Fi/Ethernet IPv4 address: `./dev.sh --lan 192.168.1.20`. Allow incoming
connections to port 9090 through your firewall if necessary.

LAN mode exposes only the nginx proxy on all IPv4 interfaces; the API and Vite
stay behind it. It sets auth/trusted origins and same-origin frontend URLs for
that run, without editing `.env` files. Normal startup binds the proxy to
`127.0.0.1`. Use LAN mode only on trusted networks: it serves HTTP, exposes
development tools and your development data, and is not a production deployment.
Browser features requiring a secure context (camera APIs, service workers, and
push notifications) need HTTPS on non-localhost devices. OAuth providers may
also require a registered HTTPS callback URL.

## Resetting the development database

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

## Development fixtures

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
`itemize-graphql/scripts/dev-fixtures/README.md` (private backend submodule) for
fixture structure and ownership details.

## Manual setup (alternative)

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
[AGENTS.md](../AGENTS.md#local-quality-gates).

## V1.0 scope and backlog

The shared V1.0 backlog is tracked in the private GitHub Project
([Itemize V1.0](https://github.com/users/bsteinig/projects/5), private — requires
project access) across `bsteinig/itemize-stack`, `bsteinig/itemize-graphql`, and
`bsteinig/itemize-web`. **`itemize-iOS` is not part of V1.0.**

V1.0 means Itemize is ready to release confidently to the world as a
self-hostable tool and to offer as a hosted service in a **closed beta for
trusted users**. This is a readiness goal, not just a feature milestone: the
backlog can include features, fixes, user-data handling, security, reliability,
deployment, documentation, and operational readiness. These are areas to
evaluate, not a claim that each is complete or a fixed launch checklist.
Public hosted availability and iOS parity are not V1.0 requirements.

GitHub issues are the durable backlog; the project organizes that work across
the three repositories. The backlog is intentionally incremental, not an
exhaustive specification written up front.

- Before starting V1.0 work or filing a follow-up, search the project and
  relevant repositories' existing issues. Reuse an existing issue rather than
  duplicating it.
- File an issue in the repository that owns the work: API, persistence, auth,
  and backend data handling in `itemize-graphql`; web UI in `itemize-web`;
  deployment, self-hosting, operations, and cross-repository coordination in
  `itemize-stack`. Keep existing issues where they are unless a transfer is
  explicitly agreed.
- Add V1.0 issues to the project; creating an issue alone does not guarantee
  project membership. Use the GitHub UI or
  `gh project item-add 5 --owner bsteinig --url <issue-url>`.
- Describe the problem or desired outcome, relevant context, and acceptance
  criteria. Link related issues and dependencies across repositories; use a
  coordinating stack issue when work needs separate repository-level issues.
  Record discovered gaps and deferred work in issues, not only chat or TODOs.
- Keep project status accurate using **Backlog**, **In progress**, and **Done**.
  Link implementation PRs to their issues, and mark work done only when the
  acceptance criteria are met. Do not invent priorities, dates, or release
  commitments that have not been agreed.
- Keep credentials, personal data, and private beta-user information out of
  issues and attachments. The project is private; agents without access must
  report that limitation rather than assume the backlog is empty or claim to
  have updated it.

## Documentation map

Each topic has one owner. Link to it instead of repeating it.

| Topic | Document |
| --- | --- |
| Project overview | [README.md](../README.md) |
| Local development setup, fixtures, and quality checks | This runbook (`docs/development.md`) |
| V1.0 scope and cross-repository issue tracking | [V1.0 scope and backlog](#v10-scope-and-backlog) |
| Agent working rules and quality-check commands | [AGENTS.md](../AGENTS.md) |
| Production deployment, upgrades, rollback, troubleshooting | [docs/deployment.md](deployment.md) |
| Backups and restore | [docs/azure-backups.md](azure-backups.md) |
| User-visible feature behavior | [docs/features.md](features.md) |
| Product and brand intent | [docs/context/](context/) |
| Development proxy | [gateway/README.md](../gateway/README.md) |
| Scripts | [scripts/README.md](../scripts/README.md) |
| Web design system: tokens, typography, components, UI rules | `itemize-web/DESIGN.md` *(private submodule)* |
| Backend commands, environment, tests, migrations | `itemize-graphql/README.md` *(private submodule)* |
| Backend data-access conventions | `itemize-graphql/src/repo/README.md` *(private submodule)* |
| Frontend commands and checks | `itemize-web/README.md` *(private submodule)* |
| Frontend data-layer conventions | `itemize-web/src/hooks/README.md` *(private submodule)* |
| iOS client, parity spec, and work packages | `itemize-iOS/README.md` *(private submodule)* |

## Production

Production runs one container that serves the API and the built SPA behind
Traefik, plus PostgreSQL. Follow [docs/deployment.md](deployment.md) for
installation, updates, image tags, and rollback. Uploaded media and the
database must always be backed up and restored together.
