# Itemize — Open Technical Debt

Open findings from the 2026-10-04 audit and the cleanup work that followed it.
Resolved items have been removed; see the git history of this file (through
`b3dec9b`) for the original audit and the work logs.

Already in place, no longer tracked here:
- Manual quality gates: `scripts/check.sh` and `pnpm check`/`pnpm verify`
  ([AGENTS.md](../AGENTS.md#local-quality-gates)).
- A typed error taxonomy and resolver wrappers
  ([backend AGENTS.md](../itemize-graphql/AGENTS.md)).
- Lint-enforced query keys and a declarative invalidation registry
  ([hooks README](../itemize-web/src/hooks/README.md)).
- Structural workspace scoping: required-workspace inventory reads/writes,
  persistence-level reference validation, workspace-keyed relationship loaders,
  and a lint-restricted ID-only authorization boundary
  ([repo conventions](../itemize-graphql/src/repo/README.md),
  [loader conventions](../itemize-graphql/src/loaders/README.md)).
- Backend quality gates covering source/scripts/tests, simplified repository
  plumbing, generated resolver types, and separated server composition/startup
  ([backend guide](../itemize-graphql/README.md),
  [backend AGENTS.md](../itemize-graphql/AGENTS.md)).
- Transfer persistence/service boundaries and measured request-local relationship
  batching ([repo conventions](../itemize-graphql/src/repo/README.md),
  [loader conventions](../itemize-graphql/src/loaders/README.md)).
- Migration-owned search installation, including optional BM25 and legacy setup
  reconciliation ([deployment guide](deployment.md#search-installation)).
- Typed frontend operations/fragments and intentional view mappings, feature-local
  route boundaries, shared item-table contracts, and a typed, tokenized graph
  ([hooks README](../itemize-web/src/hooks/README.md)).

The GraphQL schema can be reorganized freely: graphql-codegen sorts it on load,
so definition order never changes itemize-web's generated artifacts.

## Security and correctness

- 🟠 **`CORS_ORIGIN` defaults to `*`** (`itemize-graphql/src/env.ts`), and
  `auth.ts` passes it to Better Auth `trustedOrigins`. Since Better Auth 1.7,
  `*` matches every origin, so origin/CSRF checks are off unless `CORS_ORIGIN`
  is set. Production compose sets it, but the default is unsafe. Fix: drop `*`
  from `trustedOrigins`, or require explicit origins in production.
- **The dev seed can fail on IPv6 localhost.** `scripts/dev-fixtures/preflight.ts`
  `pinDatabaseUrl` writes IPv6 addresses as `[::1]`, which `pg` cannot resolve.
  So `./dev.sh --seed` fails where `localhost` resolves to IPv6 first.
- **Unexpected error messages are not masked in production.** They are tagged
  `INTERNAL_SERVER_ERROR` and logged, but the raw message still reaches the client.
- **Checkout resolvers use raw zod `.parse`,** so invalid input shows the zod issue
  dump as the error message. Switching to `validate()` changes user-visible text.

## Deploy and tooling

- **The image ships unpruned devDependencies.** `drizzle-kit` (a devDependency) runs
  migrations at startup. Either promote it to a dependency or migrate with
  `drizzle-orm/node-postgres/migrator`, then `pnpm prune --prod`.
- **Port mismatch:** the `Dockerfile` has `EXPOSE 4000`, but the app defaults to
  `PORT=3000` unless compose sets it. Consider `ENV PORT=4000 HOST=0.0.0.0` in the
  image.
- **`dev.sh` cleanup:**
  - uses `npx graphql-codegen` instead of `pnpm exec`;
  - a comment references the nonexistent `docker-compose.postgres.yml`;
  - `DATABASE_URL` is exported three times.
- **`.impeccable/`** (a tool artifact) sits at the stack root, untracked and not
  gitignored.

## Product gaps

The backend supports these, but there is no UI yet:
- workspace archive (the `archived` field);
- member role change (`updateWorkspaceMember`).
