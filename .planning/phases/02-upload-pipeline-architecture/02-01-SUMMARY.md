---
phase: 02-upload-pipeline-architecture
plan: 01
subsystem: api, pipeline, database
tags: [fastify, multipart, sharp, drizzle, pipeline, image-processing]

# Dependency graph
requires:
  - phase: 01-image-storage-foundation
    provides: StorageProvider interface, image-processing service, entity_images schema
provides:
  - pipelineRuns Drizzle table with migration for tracking ingestion state
  - pipeline-runs repo (createPipelineRun, updatePipelineRun, findPipelineRunById)
  - PipelineStage/PipelineStatus/PipelineError type definitions
  - runIngestPipeline orchestrator (validate → store original → generate variants)
  - POST /api/ingest multipart upload route with auth + workspace membership
  - Better Auth sign-up helper pattern for authenticated integration tests
affects: [03-extraction-spatial, 04-review-ui, 02-02]

# Tech tracking
tech-stack:
  added: []
  patterns: [pipeline state machine with DB-tracked stages, raw-first storage for recovery]

key-files:
  created:
    - itemize-graphql/src/services/pipeline/types.ts
    - itemize-graphql/src/services/pipeline/ingest-pipeline.ts
    - itemize-graphql/src/routes/ingest.ts
    - itemize-graphql/src/repo/pipeline-runs.ts
    - itemize-graphql/drizzle/0003_aromatic_flatman.sql
  modified:
    - itemize-graphql/src/db/schema.ts
    - itemize-graphql/src/index.ts
    - itemize-graphql/tests/helpers/database.ts
    - itemize-graphql/tests/integration/routes/ingest.test.ts
    - itemize-graphql/tests/unit/services/pipeline.test.ts

key-decisions:
  - "Sharp metadata for format validation over MIME type — more reliable, catches disguised files"
  - "Raw original stored before variants (PIPE-03 recovery) — if variant generation fails, original survives"
  - "Storage key namespace: {workspaceId}/ingest/{pipelineId}/{variant} — separates ingest from entity images"
  - "Better Auth sign-up API for integration test auth — manual session insertion doesn't work with Better Auth's session lookup"
  - "clearTestDb extended to clean session/account tables — prevents stale auth state between tests"

patterns-established:
  - "Pipeline state machine: DB record tracks currentStage through validating → storing_original → generating_variants → completed/failed"
  - "PipelineError with stage context: custom error class carrying which stage failed for structured error responses"
  - "Integration test auth via Better Auth sign-up: signUpAndGetCookie() + createWorkspaceForUser() pattern"

requirements-completed: [UPLD-05, PIPE-02, PIPE-03]

# Metrics
duration: 15min
completed: 2026-04-05
---

# Phase 02 Plan 01: Backend Ingest Pipeline Summary

**POST /api/ingest endpoint with multipart upload, Sharp validation, pipeline state tracking in pipelineRuns table, and raw-first storage for recovery**

## Performance

- **Duration:** 15 min
- **Started:** 2026-04-05T16:46:40Z
- **Completed:** 2026-04-05T17:02:00Z
- **Tasks:** 2
- **Files modified:** 10

## Accomplishments
- Pipeline types (PipelineStage, PipelineStatus, PipelineError) and pipelineRuns table with Drizzle migration
- pipeline-runs repo with create/update/findById — 5 repo tests passing
- runIngestPipeline orchestrator: validate → store original → generate variants with full DB state tracking
- POST /api/ingest route: session auth, workspace membership, 10MB limit, format validation, error codes
- 20 total tests (10 integration + 10 unit) all passing, zero remaining it.todo stubs

## Task Commits

Each task was committed atomically:

1. **Task 1: Pipeline types, pipelineRuns schema, migration, and repository** - `b6d53b7` (feat)
2. **Task 2: Ingest pipeline service, upload route, route registration, and integration tests** - `b4d0d5f` (feat)

## Files Created/Modified
- `itemize-graphql/src/services/pipeline/types.ts` - PipelineStage, PipelineStatus, PipelineError exports
- `itemize-graphql/src/services/pipeline/ingest-pipeline.ts` - runIngestPipeline orchestrator
- `itemize-graphql/src/routes/ingest.ts` - POST /api/ingest multipart upload route
- `itemize-graphql/src/repo/pipeline-runs.ts` - CRUD for pipeline_runs table
- `itemize-graphql/src/db/schema.ts` - pipelineRuns table definition + PipelineRun/NewPipelineRun types
- `itemize-graphql/drizzle/0003_aromatic_flatman.sql` - Migration for pipeline_runs table
- `itemize-graphql/src/index.ts` - ingestRoutes registration
- `itemize-graphql/tests/helpers/database.ts` - pipelineRuns + session/account cleanup
- `itemize-graphql/tests/integration/routes/ingest.test.ts` - 10 integration tests
- `itemize-graphql/tests/unit/services/pipeline.test.ts` - 10 unit tests (5 repo + 5 service)

## Decisions Made
- **Sharp metadata for format validation** — MIME type from multipart headers is unreliable; Sharp detects actual image format from binary content
- **Raw-first storage (PIPE-03)** — Store unprocessed original before variant generation so the original survives if Sharp crashes during processing
- **Storage key namespace** — `{workspaceId}/ingest/{pipelineId}/raw` and `{workspaceId}/ingest/{pipelineId}/{variant}.webp` keeps ingest images separate from entity images
- **Better Auth sign-up for test auth** — Manual session row insertion doesn't work because Better Auth manages its own session lifecycle; using the actual sign-up API endpoint is the reliable pattern
- **Extended clearTestDb** — Added session and account table cleanup to prevent stale Better Auth sessions from polluting tests between runs

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Wrapped Sharp metadata call in try-catch for non-image files**
- **Found during:** Task 2 (integration tests)
- **Issue:** `sharp(textBuffer).metadata()` throws a Sharp error for non-image buffers, which was caught as a generic error (500) instead of being converted to PipelineError (400)
- **Fix:** Wrapped Sharp metadata call in try-catch, converting Sharp errors to PipelineError with stage='validating'
- **Files modified:** itemize-graphql/src/services/pipeline/ingest-pipeline.ts
- **Verification:** Unsupported format test now correctly returns 400 with code UNSUPPORTED_FORMAT
- **Committed in:** b4d0d5f (Task 2 commit)

**2. [Rule 3 - Blocking] Better Auth session lookup incompatible with manual session insertion**
- **Found during:** Task 2 (integration tests)
- **Issue:** Tests using `createTestSession()` + cookie header got 401 — Better Auth's `getSession()` doesn't recognize manually inserted session rows
- **Fix:** Created `signUpAndGetCookie()` helper using Better Auth's actual `/api/auth/sign-up/email` endpoint, and `createWorkspaceForUser()` for direct DB workspace creation
- **Files modified:** itemize-graphql/tests/integration/routes/ingest.test.ts, itemize-graphql/tests/helpers/database.ts
- **Verification:** All 10 integration tests pass with proper auth
- **Committed in:** b4d0d5f (Task 2 commit)

---

**Total deviations:** 2 auto-fixed (1 bug, 1 blocking)
**Impact on plan:** Both fixes necessary for correctness. The Better Auth testing pattern is a reusable pattern for all future integration tests.

## Issues Encountered
None beyond the auto-fixed deviations.

## User Setup Required
None - no external service configuration required.

## Known Stubs
None - all functionality is wired and working.

## Next Phase Readiness
- POST /api/ingest endpoint fully operational with auth, validation, and pipeline processing
- Frontend (Plan 02) can now implement the upload UI to hit this endpoint
- Pipeline state machine extensible for Phase 3 (LLM extraction stages)
- pipelineRuns table ready for Phase 3/4 to read pipeline results

---
*Phase: 02-upload-pipeline-architecture*
*Completed: 2026-04-05*
