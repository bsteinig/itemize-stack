# Working on Itemize

Itemize is a workspace-scoped personal inventory application. It tracks items,
categories, locations, tags, nested containment, and images. Use this guide for
repository-specific working rules; inspect the implementation before assuming a
feature or workflow behaves as described in older documents.

## V1.0 planning and issue tracking

- The shared backlog is [Itemize V1.0](https://github.com/users/bsteinig/projects/5)
  for `itemize-stack`, `itemize-graphql`, and `itemize-web`; `itemize-iOS` is
  excluded from V1.0.
- V1.0 targets a confidently releasable self-hosted tool and a hosted closed
  beta for trusted users, including feature work, fixes, user-data handling,
  and operational readiness, not just feature completion.
- Follow [V1.0 scope and backlog](README.md#v10-scope-and-backlog): search for
  existing issues before starting V1.0 work, create or reuse issues in the
  owning repository, add them to the project, link cross-repository
  dependencies and implementation PRs, and keep status accurate.
- Track discovered V1.0 gaps and deferred work in issues rather than only chat
  or TODOs. Do not attempt to enumerate the entire release backlog up front or
  assume all repository work belongs to V1.0.
- If project access is unavailable, report it; do not claim backlog review or
  project updates succeeded. Never include secrets or private user data in
  issues.

## Repository Boundaries

This is a stack repository with three Git submodules, not a single pnpm
workspace. The submodules have independent histories, dependencies, and
lockfiles.

| Location | Responsibility |
| --- | --- |
| [itemize-graphql/](itemize-graphql/) | Fastify/Mercurius API, authentication, PostgreSQL persistence, media processing |
| [itemize-web/](itemize-web/) | React/Vite client, TanStack Router and Query, UI components |
| [itemize-iOS/](itemize-iOS/) | Native SwiftUI client; currently the web feature parity spec and work packages ([AGENTS.md](itemize-iOS/AGENTS.md)) |
| [dev.sh](dev.sh), [gateway/](gateway/) | Local service orchestration and nginx proxy |
| [Dockerfile](Dockerfile), [docker/](docker/), [docker-compose.prod.yml](docker-compose.prod.yml) | Unified production image, entrypoint, and deployment |
| [scripts/](scripts/) | Proxy, installation, backup, and maintenance utilities |
| [docs/](docs/) | Deployment, backups, feature behavior; product and design context in `docs/context/` |

- Inspect Git status in the stack and each submodule you will touch. Preserve
  unrelated changes, including existing submodule pointer changes.
- Run package commands from the owning submodule, or use `pnpm --dir` as below.
  Install dependencies there; do not create a root package manifest or lockfile.
- For an explicitly requested commit, commit application changes in their owning
  submodule before updating the stack's pointer. Do not commit or advance pointers
  as an incidental part of an edit.
- Read any more-specific instructions in the area being changed. Keep changes
  scoped, identify files before editing, and make a short plan for nontrivial work.

## Sources of Truth

- Use package manifests, configuration, and current code to establish executable
  behavior. Existing documentation and generated project summaries can lag behind.
- Use [docs/context/itemize_product_vision.md](docs/context/itemize_product_vision.md),
  [docs/context/itemize_design_doc.md](docs/context/itemize_design_doc.md), and
  [docs/context/itemize_brand_identity.md](docs/context/itemize_brand_identity.md)
  for product and brand intent. The web design system (tokens, type scale,
  components, enforced rules) is [itemize-web/DESIGN.md](itemize-web/DESIGN.md);
  read it before any UI change. Surface conflicts with the implementation rather
  than silently expanding scope to reconcile them.
- Each topic has one owning document; the
  [documentation map](README.md#documentation-map) lists them. Update the owner
  instead of repeating facts elsewhere. In particular,
  [docs/deployment.md](docs/deployment.md) owns all production operations and
  [docs/features.md](docs/features.md) owns cross-cutting feature behavior.
- Refer to each package's ESLint, Prettier, and TypeScript configuration instead
  of copying formatting rules into new configuration. Follow nearby naming and
  module patterns.

## Development and Verification

Local development requires Node.js 24+, pnpm, Docker with Compose, and nginx.
The backend pins pnpm in its [package.json](itemize-graphql/package.json).
Install dependencies separately with `pnpm --dir itemize-graphql install` and
`pnpm --dir itemize-web install` when needed.

Assume the user already runs `./dev.sh`. Check before starting duplicate services
or restarting anything. The script starts PostgreSQL, applies migrations, starts
the API and Vite, runs a GraphQL code-generation watcher, and starts the proxy at
http://localhost:9090. `./dev.sh -v` streams logs; otherwise inspect `logs/`.
Stopping the script leaves PostgreSQL running.

Commands below run from the stack root:

| Purpose | Backend | Frontend |
| --- | --- | --- |
| Build and typecheck | `pnpm --dir itemize-graphql build` | `pnpm --dir itemize-web build` |
| Lint | `pnpm --dir itemize-graphql lint` | `pnpm --dir itemize-web lint` |
| Check source formatting | `pnpm --dir itemize-graphql format:check` | `pnpm --dir itemize-web format:check` |
| All tests, single run | `pnpm --dir itemize-graphql test` | `pnpm --dir itemize-web test` |
| Unit tests | `pnpm --dir itemize-graphql test:unit` | Use a focused Vitest path |
| Integration tests | `pnpm --dir itemize-graphql test:integration` | Use a focused Vitest path |

- Start validation with the smallest relevant check, for example
  `pnpm --dir itemize-graphql exec vitest run tests/unit/repo/graph.test.ts`.
  Use `pnpm --dir itemize-web exec vitest run <test-path>` for frontend tests.
- Reuse nearby tests and fixtures. Backend database helpers live in
  [tests/helpers/database.ts](itemize-graphql/tests/helpers/database.ts);
  they use in-memory SQLite with adapted PostgreSQL migrations. Passing these
  tests does not validate PostgreSQL-specific SQL, extensions, or migration
  behavior; verify those against an isolated PostgreSQL database when relevant.
  Frontend Vitest uses jsdom through [vite.config.ts](itemize-web/vite.config.ts).
- For application changes, run the affected package's build and appropriate
  tests/lint. For UI behavior, also exercise the changed flow in the browser.
  For documentation-only changes, verify paths, commands, and claims instead.
- Run formatters on changed files, not entire packages as incidental cleanup.
- Report what changed, checks actually run, and any blockers or remaining gaps.
  Do not claim success for unavailable or skipped checks.

### Writing Tests

Tests are a maintenance cost. Add one only when it guards behavior that could
realistically regress and that no existing test already covers.

- Test our behavior, not dependencies: no tests of Zod, Drizzle, DataLoader,
  Sharp, Better Auth, TanStack Query, Radix focus handling, or React rendering.
  Do not test constants, catalogs, exports, or a static map re-listed entry by
  entry.
- Prioritize workspace isolation and authorization, data integrity
  (transactions, idempotency, soft delete, history), PostgreSQL-specific SQL,
  and user data-loss paths. Extend the shared case matrices in
  [tests/helpers/](itemize-graphql/tests/helpers/) instead of hand-rolling
  per-entity copies.
- Cover a behavior at one level. Before adding a test, search the unit,
  integration, and `postgres/` suites for an existing one; extend it rather
  than duplicating it.
- Use `it.each` for variations of one rule. Do not enumerate null, empty,
  whitespace, or size permutations unless the code branches on them.
- A test must be able to fail. Use `await expect(promise).rejects` or
  `expect(() => fn()).toThrow()`, never `try { ...; expect.fail() } catch`.
  Assert the observable outcome (persisted rows, returned values, rendered
  text) rather than restating mock calls, and break the assertion once to
  confirm it fails.
- Avoid brittle detail: exact error strings from libraries, prompt wording,
  exact ranking order, Tailwind class names, DOM structure, or deep `toEqual`
  on large objects when only a few fields matter.
- In component tests, query by role, label, and text. Mock the network or data
  hooks, not child components whose behavior has its own tests. Reuse the
  shared Vitest setup ([src/test/setup.ts](itemize-web/src/test/setup.ts)) and
  helpers in [src/test/render.tsx](itemize-web/src/test/render.tsx) instead of
  per-file polyfills and `QueryClient` wrappers.

### Local Quality Gates

Quality checks are manual; there are no git hooks and no GitHub Actions checks
(the stack workflow only builds and publishes the image).

| Command | Runs |
| --- | --- |
| `pnpm check` (each package) | format check, lint, typecheck |
| `pnpm verify` (each package) | `check` plus tests; the backend adds `test:postgres` (throwaway PostgreSQL 16 container via Docker) |
| [scripts/check-schema-drift.sh](scripts/check-schema-drift.sh) | regenerates `itemize-web` GraphQL artifacts from `pnpm --dir itemize-graphql schema:print` into a temp dir and requires the committed files to match |
| [scripts/check.sh](scripts/check.sh) | `verify` for both packages plus the drift check (`--quick` runs only `check`) |

- Before finishing application work, run `pnpm check` in each changed package,
  or `scripts/check.sh` for the full set.
- Any GraphQL schema change, or any edit (including formatting) to a `graphql()`
  document in `itemize-web/src`, must be followed by committing the regenerated
  `itemize-web/schema.graphql` and `itemize-web/src/graphql/`; confirm with
  `scripts/check-schema-drift.sh`.

## Backend Working Rules

- GraphQL schema and resolvers live in [src/graphql/](itemize-graphql/src/graphql/),
  one file per domain, with resolver wrappers and typed errors as described in
  the backend [AGENTS.md](itemize-graphql/AGENTS.md#graphql-resolvers-and-errors).
  Keep database access in [src/repo/](itemize-graphql/src/repo/) and follow its
  [conventions](itemize-graphql/src/repo/README.md), request batching
  in [src/loaders/](itemize-graphql/src/loaders/), and service workflows in
  [src/services/](itemize-graphql/src/services/). HTTP endpoints live in
  [src/routes/](itemize-graphql/src/routes/).
- Use ESM imports with `.js` extensions. Reuse validation in
  [src/validation/schemas.ts](itemize-graphql/src/validation/schemas.ts).
- Preserve authentication and workspace authorization at API boundaries. Scope
  inventory reads and writes to the authorized workspace, including related IDs,
  nested entities, bulk operations, and media access. A client-provided ID is not
  proof of access.
- Preserve soft-delete filtering and restore behavior for entities that support
  it. Avoid blanket assumptions about every table having the same lifecycle.
- Reuse DataLoaders for relationship resolution and preserve pagination and query
  bounds. See [the query worklog](docs/context/unbounded-queries-worklog.md) when
  changing list or search behavior.
- Database schema changes belong in [src/db/schema.ts](itemize-graphql/src/db/schema.ts)
  with generated migrations in [drizzle/](itemize-graphql/drizzle/). Generate with
  `pnpm --dir itemize-graphql db:generate`, review the SQL and metadata, and apply
  with `pnpm --dir itemize-graphql db:migrate` only against the intended database.
  Do not rewrite previously applied migrations to change an existing database.

## Frontend Working Rules

- Follow the existing React, TanStack, Tailwind, and shadcn/Radix patterns. Use
  `@/` imports and shared primitives in [src/components/ui/](itemize-web/src/components/ui/).
  Keep product copy calm, capable, and precise. Follow
  [itemize-web/DESIGN.md](itemize-web/DESIGN.md) for tokens, typography, and
  component styling; add new tokens or recipes there and in `src/styles.css`
  together.
- Edit route files in [src/routes/](itemize-web/src/routes/), not the generated
  [src/routeTree.gen.ts](itemize-web/src/routeTree.gen.ts). Authenticated application
  routes live under `_app/`; public authentication routes live under `_auth/`.
- Keep data fetching and mutations in domain hooks and follow the
  [data-layer conventions](itemize-web/src/hooks/README.md): keys from
  [src/lib/query-keys.ts](itemize-web/src/lib/query-keys.ts), invalidation through
  [src/lib/invalidation-registry.ts](itemize-web/src/lib/invalidation-registry.ts),
  and `graphql()` documents for new or changed operations. Reuse
  `useBulkMutation` for workflows that already use bulk creation.
- Reuse shared entity and asset types from
  [src/types/base-entity.ts](itemize-web/src/types/base-entity.ts), rather than
  creating competing definitions.
- Coordinate API changes with the frontend operations and types. Inspect
  [codegen.ts](itemize-web/codegen.ts) before regenerating artifacts; the dev script
  already runs its watcher. It reads the live schema at
  `http://localhost:3000/graphql` and documents in `src/**/*.{ts,tsx}`, then writes
  client artifacts under [src/graphql/](itemize-web/src/graphql/) and
  [schema.graphql](itemize-web/schema.graphql). Change source operations and the
  backend schema, not generated output. With the API running, a one-shot run is
  `pnpm --dir itemize-web exec graphql-codegen --config codegen.ts`. Without the
  API, generate from the printed schema instead:
  `pnpm --dir itemize-graphql schema:print /tmp/itemize-schema.graphql` and then
  `CODEGEN_SCHEMA=/tmp/itemize-schema.graphql pnpm --dir itemize-web exec graphql-codegen --config codegen.ts`.

## Operational Safety

- Production uses the root Dockerfile: one Fastify application container serves
  the API and built SPA behind Traefik, alongside PostgreSQL. nginx is for local
  development, not the root production stack. Check the root
  [CI workflow](.github/workflows/ci-cd.yml) when changing image builds.
- The product version comes from `vX.Y.Z` tags on this repository, not from
  submodule `package.json` files. Release notes are written at release time in
  `itemize-web/src/content/release-notes.json`. Do not push release tags or
  move `latest` unless the user asks; follow [docs/releasing.md](docs/releasing.md).
- Preserve same-origin API/auth behavior. Do not bake a development API URL into
  the production frontend or introduce a separate frontend deployment implicitly.
- Do not run `./dev.sh --reset-db`, `db:clean`, volume deletion, or destructive
  migration/restore commands without explicit authorization. Starting the dev
  stack also applies migrations; it is not a read-only verification step.
- Never overwrite existing environment files, expose credentials in logs, or use
  real user data as disposable fixtures. Consult
  [src/env.ts](itemize-graphql/src/env.ts) and [.env.example](.env.example) for settings.
- Database and uploaded media must be preserved together. Before deployment or
  backup changes, read [docs/deployment.md](docs/deployment.md) and
  [docs/azure-backups.md](docs/azure-backups.md).
  Preserve the Compose project name and existing volume mappings.
