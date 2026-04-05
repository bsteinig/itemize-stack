---
phase: 01-image-storage-foundation
plan: 02
subsystem: api, frontend
tags: [graphql, dataloader, fastify-route, auth-gating, react, image-display, webp]

# Dependency graph
requires:
  - phase: 01-00
    provides: "Test scaffolds and directory structure"
  - phase: 01-01
    provides: "entityImages table, StorageProvider, image processing service, entity-images repository"
provides:
  - "DataLoader batch function for entity images (composite entityType:entityId keys)"
  - "GraphQL EntityImage type with thumbnailUrl, displayUrl, originalUrl fields"
  - "Item type extended with images[] and primaryImage GraphQL fields"
  - "Auth-gated GET /api/images/:id/:variant Fastify route (session + workspace membership)"
  - "Frontend EntityImageData type, GraphQL fragments, transformer support"
  - "EntityMetadataCard renders primary image at top of card"
  - "Seed script for testing image display pipeline"
affects: [02-image-upload-pipeline, 03-llm-extraction, 04-review-ui]

# Tech tracking
tech-stack:
  added: []
  patterns: [auth-gated-image-serving, dataloader-composite-keys, graphql-computed-url-fields]

key-files:
  created:
    - itemize-graphql/src/loaders/entity-images.ts
    - itemize-graphql/src/routes/images.ts
    - itemize-graphql/scripts/seed-test-image.ts
  modified:
    - itemize-graphql/src/loaders/index.ts
    - itemize-graphql/src/graphql/schema.ts
    - itemize-graphql/src/graphql/resolvers.ts
    - itemize-graphql/src/index.ts
    - itemize-graphql/tests/integration/routes/images.test.ts
    - itemize-web/src/data/types/item.ts
    - itemize-web/src/data/fragments/item.ts
    - itemize-web/src/data/transformers/item.ts
    - itemize-web/src/components/shared/entity/entity-metadata-card.tsx
    - itemize-web/src/lib/query-keys.ts
    - itemize-web/src/routes/_app/_layout/items/$id.tsx

key-decisions:
  - "Cast entityType to union type in DataLoader — Drizzle PG enum requires 'item' | 'category' | 'location', not plain string"
  - "Image URLs are computed in resolvers, not stored in DB — /api/images/:id/:variant pattern keeps URLs consistent"
  - "Auth check before variant validation — 401 returned for invalid variants when unauthenticated"
  - "Cache-Control: private, max-age=31536000, immutable — images are immutable once stored"

patterns-established:
  - "Auth-gated image serving: session cookie + workspace membership check before file streaming"
  - "DataLoader composite keys: 'entityType:entityId' format for polymorphic entity lookups"
  - "GraphQL computed URL fields: resolvers construct /api/images/:id/:variant URLs from image records"
  - "Frontend optional image display: primaryImage prop renders only when present, no placeholder"

requirements-completed: [IMGS-02, IMGS-03]

# Metrics
duration: 9min
completed: 2026-04-05
---

# Phase 01 Plan 02: Image API Layer & Frontend Display Summary

**DataLoader + GraphQL EntityImage type with auth-gated /api/images/:id/:variant serving route and EntityMetadataCard primary image display — 20 passing tests**

## Performance

- **Duration:** 9 min
- **Started:** 2026-04-05T02:57:53Z
- **Completed:** 2026-04-05T03:07:33Z
- **Tasks:** 3
- **Files modified:** 15

## Accomplishments
- DataLoader batch function for entity images with composite entityType:entityId keys
- GraphQL EntityImage type with computed thumbnailUrl/displayUrl/originalUrl fields on Item.images[] and Item.primaryImage
- Auth-gated Fastify route at /api/images/:id/:variant with session + workspace membership checks, ENOENT handling, and immutable caching
- Frontend EntityImageData type, ITEM_IMAGE_FIELDS fragment, transformer pipeline support
- EntityMetadataCard renders primary image at top of card with lazy loading, no placeholder for items without images
- Seed script for end-to-end testing of image display pipeline
- 3 new integration tests for auth enforcement on image serving route (20 total with Plan 01 tests)

## Task Commits

Each task was committed atomically:

1. **Task 1: DataLoader, GraphQL schema/resolvers, and auth-gated image serving route** - `f3b91bb` (feat, itemize-graphql)
2. **Task 2: Frontend types, fragments, transformers, and EntityMetadataCard image display** - `3096245` (feat, itemize-web)
3. **Task 3: Seed script for test image seeding** - `ad7cae6` (chore, itemize-graphql)

**Submodule pointer update:** `c74321e` (chore, parent repo)
**Plan metadata:** [pending final commit] (docs: complete plan)

## Files Created/Modified
- `itemize-graphql/src/loaders/entity-images.ts` - DataLoader batch function for entity images
- `itemize-graphql/src/loaders/index.ts` - Registered imagesByEntity DataLoader
- `itemize-graphql/src/graphql/schema.ts` - EntityImage type, Item.images[] and Item.primaryImage fields
- `itemize-graphql/src/graphql/resolvers.ts` - images and primaryImage field resolvers with URL construction
- `itemize-graphql/src/routes/images.ts` - Auth-gated image serving with session + workspace checks
- `itemize-graphql/src/index.ts` - Registered imageRoutes before Mercurius
- `itemize-graphql/tests/integration/routes/images.test.ts` - 3 integration tests for 401 auth enforcement
- `itemize-graphql/scripts/seed-test-image.ts` - Seed script for test image generation
- `itemize-web/src/data/types/item.ts` - EntityImageData type, ItemDetailData extended
- `itemize-web/src/data/fragments/item.ts` - ITEM_IMAGE_FIELDS fragment, ITEM_DETAIL_FIELDS updated
- `itemize-web/src/data/transformers/item.ts` - GraphQLItemDetail extended, images/primaryImage passthrough
- `itemize-web/src/components/shared/entity/entity-metadata-card.tsx` - primaryImage display at card top
- `itemize-web/src/lib/query-keys.ts` - entityImageKeys factory
- `itemize-web/src/routes/_app/_layout/items/$id.tsx` - primaryImage prop passed to EntityMetadataCard
- `itemize-web/schema.graphql` - Codegen output updated with EntityImage type

## Decisions Made
- Cast entityType to `'item' | 'category' | 'location'` union in DataLoader batch function — Drizzle PG enum columns require exact type matching, not plain strings.
- Image URLs computed in resolvers (`/api/images/${img.id}/variant`), not stored in DB — keeps URLs flexible and consistent across environments.
- Auth check runs before variant validation — unauthenticated requests get 401 even for invalid variants, preventing information leakage.
- `Cache-Control: private, max-age=31536000, immutable` for image responses — images are immutable once stored, aggressive caching appropriate.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Cast entityType in DataLoader batch function**
- **Found during:** Task 1 (TypeScript compilation)
- **Issue:** `entityType` parsed from composite key is `string`, but Drizzle's `eq()` requires the column's enum union type `'item' | 'category' | 'location'`
- **Fix:** Added `as 'item' | 'category' | 'location'` cast to parsed entityType
- **Files modified:** `itemize-graphql/src/loaders/entity-images.ts`
- **Verification:** `npx tsc --noEmit` exits 0
- **Committed in:** `f3b91bb` (Task 1)

---

**Total deviations:** 1 auto-fixed (1 bug)
**Impact on plan:** Minor type cast needed for Drizzle type safety. No scope creep.

## Issues Encountered
- Pre-existing TypeScript error in `itemize-web/src/components/workspace/workspace-tabs.tsx` (unused `useApp` import) — not caused by our changes, not fixed per scope boundary rules.
- Pre-existing test failures (14 test files) in backend test suite — bulk-operations, auth/password, item-history, validation schemas. All unrelated to our changes.

## User Setup Required
None - no external service configuration required.

## Next Phase Readiness
- Complete image display pipeline ready: DB → DataLoader → GraphQL → Frontend
- Auth-gated serving route ready for browser requests
- Seed script available for manual E2E testing: `npx tsx scripts/seed-test-image.ts <itemId>`
- EntityMetadataCard image display ready for real image data from ingestion pipeline (Phase 02+)
- Test infrastructure in good shape: 20 passing tests covering image processing, repo, and route auth

---
*Phase: 01-image-storage-foundation*
*Completed: 2026-04-05*

## Self-Check: PASSED

- All 15 created/modified files verified present
- All 3 task commits verified in git log (f3b91bb, 3096245, ad7cae6)
- Submodule pointer commit verified (c74321e)
- TypeScript compiles clean (backend: 0 errors, frontend: 1 pre-existing unrelated error)
- All 20 relevant tests pass (7 image-processing + 10 entity-images + 3 integration)
