# Itemize — Technical Debt Audit (first pass, 2026-10-04)

Scope: stack repo, `itemize-graphql`, `itemize-web`. Findings were spot-verified;
items marked *(unverified)* came from automated exploration only.

## Theme summary

The architecture *intent* is sound (layered backend, hook-based frontend data
layer, unified deploy). The debt is mostly **conventions that exist on paper but
are enforced nowhere**, so each agent generation partially followed them. Three
root causes:

1. **No CI quality gate.** Nothing runs lint, typecheck, or tests on any repo.
   Conventions decay without enforcement.
2. **Legacy layers never deleted.** Standalone deploys, SQLite, JWT auth, and the old
   table/type systems all left artifacts that tell agents conflicting stories.
3. **Monolith files.** Agents append to the biggest file nearest the change
   (`resolvers.ts`, route files, `invalidation-registry.ts`).

---

## P0 — Fix first (misleading or risky)

| # | Issue | Evidence | Fix |
|---|---|---|---|
| 1 | ✅ **Addressed 2026-10-05.** Submodule CI still builds and **publishes standalone images** on every push to main; the web image bakes in `VITE_API_URL`, which the deploy model forbids | `itemize-graphql/.github/workflows/ci-cd.yml`, `itemize-web/.github/workflows/ci-cd.yml` | Replace with lint+typecheck+test workflows; delete the image publishing |
| 2 | ✅ **Addressed 2026-10-05.** **No CI runs tests/lint/typecheck anywhere**; the stack CI only runs `docker build` | `.github/workflows/ci-cd.yml` | Add PR checks per submodule; add a Postgres service job for `TEST_POSTGRES_URL` suites (search, auth, checkouts, transfer are skipped without it) |
| 3 | ✅ **Addressed 2026-10-06.** Legacy standalone deploy artifacts contradict AGENTS.md | `itemize-graphql/{docker/Dockerfile,docker-compose.yml,docker-compose.dev.yml}` (uses `JWT_SECRET`, port 3000), `itemize-web/docker/{Dockerfile,nginx.conf}` | Delete; keep `entrypoint.sh` only if moved to the stack repo |
| 4 | ✅ **Addressed 2026-10-06** (except pruning). Prod image carries SQLite leftovers | `Dockerfile` installs `sqlite-dev`/`sqlite-libs`; `entrypoint.sh` `touch /app/data/app.db`; copies `src/env.ts` (unused by `drizzle.config.ts`); ships unpruned devDependencies | Drop SQLite pkgs and the touch; `pnpm prune --prod` (keep drizzle-kit as a prod dependency or run migrations from a dedicated stage) |
| 5 | ✅ **Addressed 2026-10-06.** Agent instructions disagree | Root AGENTS.md: "Node 22.12+"; both `engines`: `>=24 <25`; Docker: 24.21. Root AGENTS says README is the ops source of truth; the submodule AGENTS files point to `docs/deployment.md`. README (781 lines) and `docs/deployment.md` (430) overlap | Pick one deploy doc; trim README to setup + links; fix the Node version |
| 6 | ✅ **Addressed 2026-10-06.** Stale backend docs | `itemize-graphql/docs/{TESTING,TEST_QUERIES,VALIDATION,TROUBLESHOOTING}.md` (~1,550 lines, last touched Oct–Nov 2025; TROUBLESHOOTING still references `JWT_SECRET`) | Delete or rewrite; stale docs are actively harmful to agents |
| 7 | ✅ **Addressed 2026-10-06.** Dead repo functions with latent bugs | `repo/users.ts` `findUsersByIds` queries only `ids[0]` ("Simplified for now"); `findItemsBy{User,Category,Location}Id` skip the soft-delete filter; `getAllUsers`/`getAllItems` are unbounded. **All have zero callers** | Delete them. An agent finding them later will assume they work |
| 8 | ✅ **Addressed 2026-10-06.** Placeholder actions shipped in UI | `items/$id.tsx:173,281-287`, `locations/$id.tsx:118,174-180`, `categories/$id.tsx` contain `console.log` Export/Archive handlers and TODOs | Remove the menu items until implemented |

## P1 — Structural (biggest leverage for future agents)

### Backend
- ✅ **Addressed 2026-10-06** (see the item 4 work log). **`graphql/resolvers.ts` (2,268 lines)**: 67× `requireAuth`, ~30× `requireWorkspaceMembership`,
  ~80× `validate`, 45× `throw new Error`. Split by domain (`resolvers/{items,tags,workspaces,
  metadata,review,checkouts}.ts` + `object-resolvers.ts` + `scalars.ts`) and introduce
  wrappers like `workspaceMember(schema, handler)` / `workspaceAdmin(...)` that do
  auth+validate+membership in one place. Pair with `schema.ts` (988 lines) split by domain.
- **Authorization isn't structural.** Workspace scoping is spread across resolvers, loaders,
  `assertItemRefsInWorkspace`, and optional `workspaceId` repo params. Make repo lookups
  for protected entities take a *required* workspace (`findItemInWorkspace(id, wsId)`), and
  add cross-workspace negative tests per FK type (category, location, tag, parent, image,
  metadata). Examples where the guarantee is implicit: `Item.parent` (~:1893),
  `Item.images` (~:1909), `Item.metadata` (~:1906). *(Line numbers from exploration.)*
- ✅ **Addressed 2026-10-06** (see the item 4 work log). **No error taxonomy.** Plain `Error`, `ValidationError extends GraphQLError`, and ad hoc
  REST JSON codes all coexist. Add `NotFound/Forbidden/Conflict/Validation` classes plus one
  Mercurius `errorFormatter` and a matching Fastify error handler.
- **Repo layer conventions are implicit.** Mixed naming (`find`/`get`/`list`/`resolve`/`ensure`),
  mixed missing-row behavior (return undefined vs throw), and two DB-access styles
  (`await getDb()` vs `db = getDbSync()` param for transactions). Repos also hold policy
  (`repo/checkouts.ts:43-74`, `repo/workspace-refs.ts`). `repo/items.ts` duplicates its filter
  builder between paginated and unpaginated paths (~:131-270). Write a short
  `src/repo/README.md` contract and refactor toward it.
- **Service bypasses repos**: `services/workspace-transfer/export.ts:109-134` uses raw `db.select`.
- **Big services**: `workspace-transfer/import.ts` (951) and `validation.ts` (810) should split
  into parse → validate → id-remap → persist → media phases.
- **`index.ts` (362)** is a bootstrap god-file (security, metrics, routes, GraphQL, static,
  workers, lifecycle) and uses `resolvers as any`. Extract `register*` plugins and type the
  Mercurius context.
- **Resolver N+1 / duplicate work**: `PipelineRun.proposedItems` and `itemCount` each fetch the
  same rows; `Item.images`/`primaryImage` load twice; `Item.tags` loads per tag.
- **Triple-sourced types**: GraphQL SDL, Zod schemas, and the Drizzle schema each define shapes.
  At minimum, generate resolver types (graphql-codegen `typescript-resolvers`) to kill the `any` args.
- **Migration history** shows repair churn (`0005_restore_search_infrastructure`), plus a
  dev-time `init-extensions.sql` re-applied by `dev.sh`. Search infra should live in migrations only.
- ✅ **Addressed 2026-10-06.** `schema.ts` (894) could be split per domain and re-exported.

### Frontend
- **Two invalidation systems.** `lib/invalidation-registry.ts` (888 lines, hand-written per-mutation
  strategies) *plus* 14 files calling `invalidateQueries` directly, including route files and
  member hooks. Make the registry declarative (a mutation→key-factory map) and lint-ban direct
  `invalidateQueries` outside it.
- **Query keys bypassed**: 14 files use inline `queryKey: [...]` despite `lib/query-keys.ts`.
  Add an ESLint `no-restricted-syntax` rule.
- **GraphQL calls outside hooks**: `providers/app-context.tsx`, `workspace-settings.tsx`,
  `create-workspace-dialog.tsx`, `mode-toggle.tsx`, `routes/_app/_layout/out.tsx`, `onboarding.tsx`.
- **Route files are feature modules**: `add.tsx` 937, `items/index.tsx` 767, `items/$id.tsx` 732,
  `ingest.tsx` 724, `tags/$id.tsx` 615. The detail pages (item/tag/category/location) are drifting
  copies of loading, actions, delete, record-view, and relation tabs. Extract an
  `EntityDetailShell` with per-entity config, and keep routes as thin composition.
- **Two data tables**: `PaginatedDataTable` (408) has one consumer (`items/index.tsx`), while
  `GenericDataTable` (600, 7 consumers) already supports server pagination. Delete the
  paginated one.
- **Three type homes**: `src/types/*`, `src/data/types/*`, generated `src/graphql/graphql.ts`,
  plus hook-local types (e.g. `use-items-with-filters.ts:94` declares another `Item`). Collapse
  to generated types plus one `types/` folder for intentional domain mappings.
- `graph.tsx` is the `any`/`eslint-disable` hotspot. Isolate the force-graph adapter with typed nodes and edges.
- About 111 hardcoded white/black/hex color classes (concentrated in graph and condition badges).
  Move them to semantic tokens.

## P2 — Hygiene
- ✅ **Addressed 2026-10-06.** **Unused deps (verified 0 imports)**: backend `@fastify/jwt`, `@mercuriusjs/federation`, and
  `prisma` entries in `peerDependencyRules`; web `@tanstack/nitro-v2-vite-plugin`, `next-themes`,
  `frimousse` (`@emoji-mart/react` is the one used), the `radix-ui` umbrella (individual
  `@radix-ui/*` are used instead), and `web-vitals`. Backend `uuid` is replaceable by `crypto.randomUUID`.
- `dev.sh`: uses `npx graphql-codegen` (use `pnpm exec`); comments reference nonexistent
  `docker-compose.postgres.yml`; `DATABASE_URL` is set 3×.
- Stack root has `.impeccable/` and `.playwright-mcp/` tool artifacts (the latter is
  dockerignored but not gitignored); `logs/` accumulates rotated nginx logs.
- Backend `lint`/`format` scripts special-case fixture paths. Formatting doesn't cover `tests/` or `scripts/`.
- Tests: backend has 51 files, but SQLite runs can't validate PG search, sequences, or locking.
  Frontend tests concentrate on ingest/import (500-line mock-heavy suites) with nothing on
  query keys, the invalidation registry, the tables, or the entity actions.

## Suggested order of work
1. ~~CI gates (lint/typecheck/test + PG job) and delete the submodule image publishing~~ (done; see below).
2. ~~Delete legacy: standalone docker files, stale docs, dead repo functions, unused deps, UI placeholders~~ (done; see below).
3. ~~Reconcile AGENTS.md/README/deployment.md into one source of truth; add `repo/README.md` and frontend data-layer conventions~~ (done; see below).
4. ~~Backend: error taxonomy + resolver wrappers → split `resolvers.ts`/`schema.ts` by domain~~ (done; see below).
5. Frontend: query-key and invalidation lint rules → declarative registry → `EntityDetailShell` → delete `PaginatedDataTable` → unify types.
6. Scoped-by-construction repo lookups plus cross-workspace negative tests.

### Running items 4 and 5 in parallel

Each item stays in its own submodule. They touch at three points:

- **Schema order:** splitting `schema.ts` by domain does not affect itemize-web.
  graphql-codegen sorts the schema when it loads it, and the `schema-ast` plugin
  sorts by default, so the generated `schema.graphql` and `src/graphql/` do not
  depend on definition order. Verified on 2026-10-06: reversing every definition,
  field, argument and enum value regenerated byte-identical artifacts. The backend
  refactor is safe if `scripts/check-schema-drift.sh` passes without regenerating.
- **Error messages:** `checkout-control.tsx` shows `errors[0].message` to the user,
  and no frontend code reads `extensions.code`. The error taxonomy may add codes,
  but it must keep existing message text.
- **API contract:** item 5 uses the current schema and generated types; neither
  item changes the GraphQL contract. Each logs its work in its own section here,
  and the stack submodule pointers are bumped at the end.

---

## CI work log (2026-10-05)

**Done**
- Removed the submodule `ci-cd.yml` image publishing. Quality checks are **manual**
  (solo-developer decision; GitHub Actions only builds the image; git hooks were tried and removed
  as too much friction): `pnpm check` / `pnpm verify` per package (the backend's `test:postgres`
  uses a throwaway PostgreSQL 16 container), `scripts/check-schema-drift.sh`, and `scripts/check.sh`.
- Drift check: offline `pnpm schema:print` → web codegen into a temp dir (`CODEGEN_SCHEMA`,
  `CODEGEN_OUT_DIR`) → must equal the committed artifacts. It never modifies the working tree.
- Removed the dead GraphQL `register`/`login` mutations and their types. Ported the stale
  `auth`/`items`/`validation` integration tests to Better Auth sessions (`signUpUser()` helper).
- One-time Prettier baseline in both submodules; `src/graphql/` (codegen output) is now Prettier-ignored.
- PG `clearTestDb()` truncates all `public` tables instead of a hand-kept list, which had missed
  `metadata`, checkouts, and push tables.

**Found during this work (not fixed)**
- 🟠 `env.ts` defaults `CORS_ORIGIN` to `*`, and `auth.ts` passes it into Better Auth
  `trustedOrigins`. Since Better Auth 1.7, `*` matches every origin, so origin/CSRF checks are
  effectively off unless `CORS_ORIGIN` is set. Production compose sets it, but the default is unsafe.
  Fix: drop `*` from `trustedOrigins` (or require explicit origins in production).
- `scripts/dev-fixtures/preflight.ts` `pinDatabaseUrl` writes IPv6 as `[::1]`, which `pg` cannot
  resolve, so `./dev.sh --seed` fails where `localhost` resolves to IPv6 first. CI uses `127.0.0.1`.
- PG suites use inconsistent DB-name guards (`*_verify` vs a `test` marker vs "not DATABASE_URL").
  Unify them in one helper.
- Sign-up/session helpers are still duplicated in `tenant-isolation`, `location-freshness`, and
  `routes/ingest` tests; migrate them to `tests/helpers/server.ts` `signUpUser()`.
- The backend `tests/` directory is not typechecked (`tsconfig.json` includes `src` only).
- Nothing enforces the checks automatically; drift is caught only when someone runs them.

## Legacy cleanup log (2026-10-06)

**Done**
- Deleted the standalone deploy files: `itemize-graphql/{docker/,docker-compose.yml,
  docker-compose.dev.yml,.dockerignore}` and `itemize-web/docker/`. The entrypoint now lives in
  the stack at `docker/entrypoint.sh`, without the SQLite `touch`.
- Root `Dockerfile`: dropped `sqlite-dev`/`sqlite-libs` and the `src/env.ts` copy. The image was
  smoke-tested against a fresh PostgreSQL: migrations ran, `/health` returned ok, and the SPA served.
- The `itemize-graphql/docs/` files were already gone. Removed the remaining references to
  legacy files from the backend README and `docs/deployment.md`. Replaced the TanStack template
  `itemize-web/README.md` (~250 lines of demo/Store/Router boilerplate) with project content.
- Deleted 14 repo functions with no callers in `src`: the 6 listed above, plus the unscoped
  `getAllCategories`, `getAllLocations`, and `getAllWorkspaces`, `findSelectOptionsByDefinitionId`,
  `findMetadataByItemId`, `deleteMetadataByItemAndDefinition`, `findTagInstanceById`,
  `deleteTagInstance`, and `findWorkspaceMembersByUserId`. Worklog items 14–21 are closed.
- Removed unused deps. Backend: `@fastify/jwt`, `@mercuriusjs/federation`, `argon2`, and
  `@better-auth/core` (transitive via `better-auth`). Web: `@tanstack/nitro-v2-vite-plugin`,
  `@tanstack/react-devtools`, `@tanstack/react-router-devtools`, `frimousse`, `next-themes`,
  `radix-ui`, and `web-vitals`. The web lockfile shrank by ~2,600 lines. The `prisma`
  `peerDependencyRules` were already gone.
- Removed the no-op UI actions:
  - entity Export/Archive (`console.log`) and the bulk "Edit Tags" (all toasting "coming soon");
  - workspace Export/Archive in the header and the danger zone;
  - the member "Change Role" toggle;
  - the workspace description field (it displayed the literal text "Descriptions aren't
    supported") and the favorite star.

  The entity menu now hides when it would be empty.

**Deferred**
- `pnpm prune --prod` in the image: `drizzle-kit` (a devDependency) runs migrations at startup.
  Either promote it to a dependency or migrate with `drizzle-orm/node-postgres/migrator`.
- These features have backend support but no UI: workspace archive (`archived` field) and member
  role change (`updateWorkspaceMember`). Workspace export already lives in Settings › Import & Export.
- Test-only repo exports (no `src` callers): `findImagesByEntityId`, `findPrimaryImageByEntityId`,
  `softDeleteEntityImage`, `findItemHistoryDetailsByHistoryId`, `recordItemMove`,
  `recordItemAccess`, `createProposedItem`, `updateProposedItem`, `deleteRecentViewsForEntity`,
  `findUserByName`, and `createUser`. Decide whether to wire up or delete each one.
- The `Dockerfile` has `EXPOSE 4000`, but the app defaults to `PORT=3000` unless compose sets it.
  Consider `ENV PORT=4000 HOST=0.0.0.0` in the image.
- `dev.sh`/README reference `docker-compose.dev-postgres.yml` (it exists), but `dev.sh` still uses
  `npx graphql-codegen`.

## Documentation reconciliation log (2026-10-06)

**Done**
- One owner per topic, listed in the root README's **Documentation map**. Root
  `AGENTS.md` now points to that map instead of naming the README as the ops
  source.
- `README.md` went from 805 to ~110 lines and now covers the overview, the doc
  map, and dev setup.
- `docs/deployment.md` owns all production operations, including image tags,
  ARM64, troubleshooting, and a self-contained rollback. Facts that existed only
  in the README were moved there: password encoding, fixed settings, scan-label
  origin, and "Check with photo".
- Deleted the finished one-time runbooks: the legacy media-volume migration with
  its rollback, and the Better Auth 1.7.7 upgrade baseline. The auth test-suite
  details moved to the backend README.
- New `docs/features.md` brings together checkout/reminders, PWA, and
  add-from-photo behavior. Before, these were split across three READMEs.
- Backend README:
  - the deployment section is now a link;
  - the Node version is fixed (22.12 → 24);
  - the missing `RETURN_REMINDERS_ENABLED` and `WEB_PUSH_*` variables are added;
  - legacy JWT/register text is removed.
- New `itemize-graphql/src/repo/README.md` (file index, scoping/soft-delete/
  transaction/return-shape conventions, known exceptions) and
  `itemize-web/src/hooks/README.md` (keys, registry, `graphql()` documents,
  types, known exceptions). Both are linked from the root and submodule
  `AGENTS.md`.
- Every relative Markdown link and anchor in the stack resolves (scripted check).

**Found during this work (not fixed)**
- About 50 frontend hook files use plain-string GraphQL operations that codegen
  neither types nor validates; only 17 use `graphql()`.
- Unscoped `findItemById`/`findCategoryById`/`findLocationById` rely on each
  caller to check `workspaceId` (P1 "scoped-by-construction" item).
- `getDb()` is just an async wrapper around `getDbSync()`; 117 call sites.

## Item 4 work log (2026-10-06)

Backend only; `itemize-web` was not touched. The GraphQL contract is unchanged:
the lexicographically sorted printed schema is identical before and after, and
`scripts/check-schema-drift.sh` passes without regenerating anything. Every
user-facing error message is byte-identical; errors only gained `extensions.code`.

**Done**
- **Error taxonomy** (`itemize-graphql/src/errors.ts`): `AppError` with
  `UnauthenticatedError` (`UNAUTHENTICATED`, 401), `ForbiddenError` (403),
  `NotFoundError` (404), `ConflictError` (409), `BadUserInputError`
  (`BAD_USER_INPUT`, 400), and `ValidationError` (`VALIDATION_ERROR`, 400; moved
  from `validation/validator.ts`, which re-exports it, and no longer a
  `GraphQLError`; serialized output is the same).
  - Errors carry `httpStatus`, not `statusCode`. Mercurius would use
    `originalError.statusCode` as the HTTP status when `data` is null, and
    GraphQL responses must stay 200.
- **One Mercurius `errorFormatter`** (`src/graphql/error-formatter.ts`). It wraps
  the default formatter and only fills a missing `extensions.code`:
  - typed error → its own code;
  - raw `ZodError` → `VALIDATION_ERROR`;
  - other errors from field execution → `INTERNAL_SERVER_ERROR`, logged at `error`.

  Errors without a field `path` are left as Mercurius produces them: syntax,
  document-validation, and variable errors, plus request-level errors such as a
  malformed body or wrong method.
- **Root Fastify error handler** (`src/http/error-handler.ts`, registered before
  every plugin). Typed errors return `{ error, code }` with their status. Everything
  else goes to Fastify's default handler, so existing REST responses are unchanged.
  The scoped handlers in `/graphql` and `routes/reminders.ts` still take precedence.
- **Typed throws, same messages**, in:
  - `auth/context.ts`;
  - all resolvers;
  - `repo/{checkouts,workspace-refs,scan-codes,entity-images,review-transaction}.ts`;
  - `services/review/{review-service,reconcile-review}.ts`.

  None of these are reachable from REST routes.
- **Wrappers** (`src/graphql/wrappers.ts`) run auth → validate → workspace check:
  - `authenticated(handler)`;
  - `authenticatedInput(schema, handler, { pick })`;
  - `workspaceMember(schema, handler)` (any role);
  - `workspaceWriter(schema, handler)` (`member`+).

  `found(row, message)` throws `NotFoundError`. There is no `workspaceAdmin`:
  every admin-role resolver first looks up an entity or workspace to learn the
  workspace ID, so it uses `authenticatedInput` + `found` + `requireRole(..., 'admin')`.
- **Split.**
  - `src/graphql/resolvers/` has 14 domain files plus `scalars.ts`, `helpers.ts`,
    and `index.ts`. `mergeResolvers` throws on duplicate fields. The largest
    domain file is `items.ts` at 487 lines.
  - Field resolvers live with their domain instead of in one
    `object-resolvers.ts`.
  - `src/graphql/schema/` uses one file per domain plus `base.ts` (roots) and
    `shared.ts`; domains use `extend type Query/Mutation`. `typeDefs` is
    exported from `schema/index.ts`.
  - Metadata mutations share a `requireCategoryEditor` helper. Paginated results
    share `offsetPageInfo`.
- **Conventions documented** in `itemize-graphql/AGENTS.md` ("GraphQL resolvers
  and errors") and in the `src/repo/README.md` return-shape rule.

**Resolvers that keep explicit checks**: these don't fit a workspace wrapper, so
they use `authenticated`/`authenticatedInput` and keep their logic unchanged.
- Entity-first lookups: item/category/location update, delete, and restore;
  workspace update and delete; member add and update; tag mutations;
  metadata and select-option mutations; `setMetadata`; `deleteMetadata`.
- Resolvers that return null or `[]` when the entity is missing: `item`,
  `category`, `location` (optional `workspaceId`), `workspaceMember`,
  `metadataDefinition(s)`, `itemHistory(Paginated)`, `pipelineRun`.
- `search`: an empty query returns `[]` before the membership check.
- `removeWorkspaceMember`: self-removal skips the admin check.
- `createItemsBulk` (spans several workspaces), `updateItemsBulk`, and
  `deleteItemsBulk` (checked per item; delete silently skips forbidden items).
- `updateUserPreferences` (membership is checked only when `defaultWorkspaceId`
  is set) and `resolveScanCode`.
- Checkout resolvers: raw zod `.parse`, with access enforced in the repo transaction.
- Review mutations: authorization happens inside the service.
- Field resolvers keep their per-field membership checks.

**Behavior change (stricter):** these resolvers used to validate arguments
before authenticating: `item`, `items`, `itemsPaginated`, `deleted*`, `category*`,
`location*`, `tags`, and `graphData`. They now authenticate first. An
unauthenticated request with invalid arguments now gets "Authentication required"
instead of "Validation failed". Nothing else changes.

**Checks run**
- `pnpm --dir itemize-graphql check`: passes. Lint warnings went from 154 to 129;
  there are no errors.
- `pnpm --dir itemize-graphql test`: 537 passed, 87 skipped. Baseline was 490 / 87.
- `pnpm --dir itemize-graphql test:postgres` (throwaway PG16 on 127.0.0.1):
  86 passed, 1 skipped; the skip depends on a fixture.
- `scripts/check-schema-drift.sh` passes. A script also compared the sorted
  printed schema against a pre-change capture (identical) and the old and new
  resolver maps (188 type.field keys, no differences).
- New tests:
  - `tests/unit/graphql/{error-formatter,wrappers,resolvers}.test.ts`;
  - `tests/unit/http/error-handler.test.ts`;
  - `tests/integration/graphql/errors.test.ts`, which covers codes end to end,
    HTTP 200 for null `data`, auth-before-validation, and untouched
    request-level errors.

**Fixed during this work (user-directed follow-up)**
- `workspaceMember(id)`, `updateWorkspaceMember`, and `removeWorkspaceMember`
  validated the ID with the UUID `idParamSchema`. `workspace_members.id` is a
  `serial` integer, so these operations always failed with "Validation failed",
  including the web client's remove-member and leave-workspace actions.
  - They now use `workspaceMemberIdParamSchema` (`src/validation/schemas.ts`).
    It accepts a decimal string or a number, requires an integer in
    1..2147483647 (int4), and passes a number to the repo. Invalid IDs still get
    "Validation failed" (`VALIDATION_ERROR`, key `id`).
  - The shared `integerIdSchema` used by metadata is unchanged.
  - Web usage (read only): `use-workspace-members.ts` maps `Number(member.id)`,
    and `use-remove-workspace-member.ts` sends `String(memberId)`, for example
    `"12"`. That passes the new validation; the regression suite checks that the
    API returns integer-string IDs.
  - These code paths are now reachable for the first time. Their checks were
    reviewed and are unchanged:
    - `workspaceMember` requires membership in the member's own workspace;
    - `updateWorkspaceMember` requires admin of the member's workspace;
    - `removeWorkspaceMember` requires admin unless the user is removing themselves;
    - both mutations keep the last-admin guard.
  - Tests: `tests/integration/graphql/workspace-members.test.ts` covers each
    resolver with a valid integer ID (also as an `Int` variable), non-numeric,
    zero, negative, fractional, and out-of-range IDs, another workspace's admin
    (`FORBIDDEN`, no change), non-admin update, self-removal, last admin
    (`CONFLICT`), and unknown IDs. Schema cases were added to
    `tests/unit/validation/schemas.test.ts`.
  - After the fix: `pnpm check` passes; `pnpm test` 573 passed / 87 skipped;
    `test:postgres` 86 passed / 1 skipped; the drift check passes and the sorted
    SDL is unchanged.

**Deferred**
- Unexpected error messages are not masked in production; masking would change
  message text. They are now tagged `INTERNAL_SERVER_ERROR` and logged.
- Inline REST `reply.status().send({ error, code })` calls were not migrated to
  typed throws, by decision; the body shape already matches.
- Checkout resolvers still use raw zod `.parse`, so invalid input shows the zod
  issue dump as the message. Switching to `validate()` would change the message.
- Pipeline, storage, workspace-transfer, and `env` throws stay plain; they are
  internal or REST-only.
- `resolvers as any` and the untyped Mercurius context in `index.ts`, and
  generated resolver types (P1 "Triple-sourced types").
- Item 6 (scoped-by-construction lookups) and the resolver N+1 items are untouched.
