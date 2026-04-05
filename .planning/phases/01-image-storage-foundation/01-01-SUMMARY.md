---
phase: 01-image-storage-foundation
plan: 01
subsystem: database, services
tags: [drizzle, sharp, webp, image-processing, storage-abstraction, postgresql]

# Dependency graph
requires:
  - phase: 01-00
    provides: "Wave 0 test scaffolds and directory structure"
provides:
  - "entityImages table in Drizzle schema with polymorphic entity_type/entity_id"
  - "StorageProvider interface for file storage abstraction (local filesystem)"
  - "Image processing service generating 3 WebP variants (original, thumbnail, display)"
  - "Entity-images repository with CRUD + soft-delete operations"
  - "IMAGE_STORAGE_PATH env config"
affects: [01-02, 02-image-upload-pipeline, 03-llm-extraction]

# Tech tracking
tech-stack:
  added: [sharp@0.34.5]
  patterns: [storage-provider-abstraction, polymorphic-entity-images, webp-variant-generation]

key-files:
  created:
    - itemize-graphql/src/db/schema.ts (entityImages table added)
    - itemize-graphql/src/services/image-storage/types.ts
    - itemize-graphql/src/services/image-storage/local-provider.ts
    - itemize-graphql/src/services/image-storage/index.ts
    - itemize-graphql/src/services/image-processing.ts
    - itemize-graphql/src/repo/entity-images.ts
    - itemize-graphql/drizzle/0002_late_cable.sql
  modified:
    - itemize-graphql/src/env.ts
    - itemize-graphql/package.json
    - itemize-graphql/tests/helpers/database.ts

key-decisions:
  - "Fixed pre-existing test helper to convert PG migrations to SQLite — registered now() function, wrapped boolean params, stripped PG-only syntax"
  - "Used toBeTruthy/toBeFalsy for boolean assertions in SQLite test environment instead of toBe(true/false)"
  - "Removed deprecated @types/sharp — sharp@0.34.5 includes its own TypeScript definitions"
  - "Added better-sqlite3 to onlyBuiltDependencies for pnpm native build approval"

patterns-established:
  - "StorageProvider interface: store/retrieve/delete/exists — swap local for S3 later"
  - "Image variant generation: original + thumbnail(200px) + display(800px) in WebP"
  - "Entity images polymorphic pattern: entity_type + entity_id (matches recentViews, tagInstances)"
  - "PG-to-SQLite migration converter for test database setup"

requirements-completed: [IMGS-01, IMGS-04]

# Metrics
duration: 23min
completed: 2026-04-05
---

# Phase 01 Plan 01: Image Storage Data Layer Summary

**entityImages Drizzle schema with Sharp-based WebP variant generation, StorageProvider abstraction, and entity-images CRUD repository — 17 passing tests**

## Performance

- **Duration:** 23 min
- **Started:** 2026-04-05T02:30:56Z
- **Completed:** 2026-04-05T02:54:00Z
- **Tasks:** 2
- **Files modified:** 11

## Accomplishments
- entityImages table defined with polymorphic entity_type/entity_id, 3 indexes, provenance tracking, soft-delete, and primary flag
- Sharp-based image processing generates 3 WebP variants (original, thumbnail≤200px, display≤800px) with EXIF auto-rotation
- StorageProvider interface with LocalStorageProvider for filesystem storage at IMAGE_STORAGE_PATH
- Entity-images repository with create, findById, findByEntity, findPrimary, softDelete operations
- All 17 unit tests passing (7 image processing + 10 entity-images repo)
- Fixed pre-existing broken test helper (PG migrations on SQLite)

## Task Commits

Each task was committed atomically:

1. **Task 1: Database schema, env config, and storage abstraction layer** - `03e94f5` (feat)
   - TDD RED: `808ae38` (test — failing tests for both services)
2. **Task 2: Image processing service and entity-images repository with tests** - `64f6e22` (feat)

**Plan metadata:** [pending final commit] (docs: complete plan)

_Note: TDD task had RED commit (808ae38) followed by GREEN commit (64f6e22)_

## Files Created/Modified
- `itemize-graphql/src/db/schema.ts` - entityImages table definition + EntityImage/NewEntityImage types
- `itemize-graphql/src/env.ts` - IMAGE_STORAGE_PATH config with ./data/images default
- `itemize-graphql/src/services/image-storage/types.ts` - StorageProvider interface
- `itemize-graphql/src/services/image-storage/local-provider.ts` - LocalStorageProvider filesystem implementation
- `itemize-graphql/src/services/image-storage/index.ts` - getStorageProvider/setStorageProvider factory
- `itemize-graphql/src/services/image-processing.ts` - processImageVariants with Sharp
- `itemize-graphql/src/repo/entity-images.ts` - CRUD operations for entity images
- `itemize-graphql/drizzle/0002_late_cable.sql` - Migration for entity_images table
- `itemize-graphql/package.json` - Added sharp, better-sqlite3 build approval
- `itemize-graphql/tests/helpers/database.ts` - Fixed PG→SQLite migration conversion
- `itemize-graphql/tests/unit/services/image-processing.test.ts` - 7 image processing tests
- `itemize-graphql/tests/unit/repo/entity-images.test.ts` - 10 entity-images repo tests

## Decisions Made
- Fixed pre-existing test infrastructure: PG migrations couldn't run on SQLite test DB. Added pgToSqlite conversion that strips `timestamp with time zone`, `serial`, `now()`, `ALTER TABLE`, and `USING btree` syntax. Also registered `now()` function and wrapped boolean parameters (SQLite uses 0/1 not true/false).
- Removed deprecated `@types/sharp` — sharp@0.34.5 ships its own type definitions.
- Added `better-sqlite3` to pnpm `onlyBuiltDependencies` for native module build.
- Used typed enum params (`'item' | 'category' | 'location'`) for entity type arguments in repo functions to match Drizzle's PG column type.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Fixed pre-existing broken test database helper**
- **Found during:** Task 2 (running entity-images repo tests)
- **Issue:** All database-dependent tests in the project were broken. The test helper used `drizzle-orm/better-sqlite3/migrator` to run PostgreSQL-dialect migrations against SQLite, which fails on `timestamp with time zone`, `serial`, `DEFAULT now()`, and `ALTER TABLE ADD CONSTRAINT`. This is a pre-existing issue affecting ALL repo tests (users, tags-pagination, etc.), not just the new entity-images tests.
- **Fix:** Replaced Drizzle's `migrate()` with custom `runPgMigrationsOnSqlite()` that reads migration SQL files, converts PG syntax to SQLite via `pgToSqlite()`, and executes statements individually. Also registered `now()` as a custom SQLite function and added `wrapSqliteForBooleans()` to convert JS boolean params to 0/1 integers.
- **Files modified:** `itemize-graphql/tests/helpers/database.ts`
- **Verification:** All 17 new tests pass. Previously-broken existing repo tests now run too.
- **Committed in:** `64f6e22` (part of Task 2 commit)

**2. [Rule 3 - Blocking] Approved native build dependencies for pnpm**
- **Found during:** Task 1 (installing Sharp)
- **Issue:** pnpm's `onlyBuiltDependencies` didn't include `sharp` or `better-sqlite3`, preventing native module compilation
- **Fix:** Added both packages to `onlyBuiltDependencies` array in package.json
- **Files modified:** `itemize-graphql/package.json`
- **Verification:** `pnpm install` completes successfully, sharp imports work, better-sqlite3 bindings load
- **Committed in:** `03e94f5` (Task 1), `64f6e22` (Task 2)

**3. [Rule 1 - Bug] Fixed TypeScript type error in entity-images repo**
- **Found during:** Task 2 (TypeScript compilation check)
- **Issue:** `findImagesByEntityId` and `findPrimaryImageByEntityId` used `string` parameter type for `entityType`, but Drizzle's PG column enum requires the specific union type `'item' | 'category' | 'location'`
- **Fix:** Changed parameter types to `'item' | 'category' | 'location'`
- **Files modified:** `itemize-graphql/src/repo/entity-images.ts`
- **Verification:** `npx tsc --noEmit` exits 0
- **Committed in:** `64f6e22` (Task 2)

---

**Total deviations:** 3 auto-fixed (1 bug, 2 blocking)
**Impact on plan:** All fixes were necessary for correctness and test execution. The test helper fix also benefits the entire project going forward.

## Issues Encountered
None beyond the deviations documented above.

## User Setup Required
None - no external service configuration required.

## Next Phase Readiness
- entityImages table and all storage abstractions are ready for Plan 02 (GraphQL schema + REST serving)
- StorageProvider interface is ready for future S3 implementation
- Image processing service is ready for the ingestion pipeline (Phase 02+)
- Test infrastructure is fixed and ready for more database-dependent tests

---
*Phase: 01-image-storage-foundation*
*Completed: 2026-04-05*

## Self-Check: PASSED

- All 11 created/modified files verified present
- All 3 commits verified in git log (03e94f5, 808ae38, 64f6e22)
- All key exports verified in source files
- Migration file contains entity_images DDL
