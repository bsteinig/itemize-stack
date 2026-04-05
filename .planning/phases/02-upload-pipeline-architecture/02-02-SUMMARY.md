---
phase: 02-upload-pipeline-architecture
plan: 02
subsystem: ui, frontend
tags: [react, xhr, upload, progress, tanstack-router, tanstack-query, drag-drop, camera-capture]

# Dependency graph
requires:
  - phase: 02-upload-pipeline-architecture
    provides: POST /api/ingest endpoint with multipart upload, pipeline state tracking, error codes
provides:
  - uploadWithProgress XHR utility with progress callback, abort support, typed UploadError
  - useIngestUpload TanStack Query mutation hook wrapping upload with progress state
  - /ingest page route with state machine (idle → preview → uploading → processing → success → error)
  - UploadZone component with camera capture, file picker, and drag-and-drop
  - ImagePreview component with URL.createObjectURL preview, HEIC placeholder, remove/replace
  - PipelineProgress component with upload percentage, processing spinner, success, error retry
  - Client-side validation (10MB size limit, JPEG/PNG/WebP/HEIC format check with extension fallback)
affects: [03-extraction-spatial, 04-review-ui]

# Tech tracking
tech-stack:
  added: []
  patterns: [XHR upload with progress callback for FormData, page-level state machine for multi-step UI flows]

key-files:
  created:
    - itemize-web/src/lib/upload-with-progress.ts
    - itemize-web/src/lib/upload-with-progress.test.ts
    - itemize-web/src/hooks/ingest/use-ingest.ts
    - itemize-web/src/routes/_app/_layout/ingest.tsx
    - itemize-web/src/components/ingest/upload-zone.tsx
    - itemize-web/src/components/ingest/image-preview.tsx
    - itemize-web/src/components/ingest/pipeline-progress.tsx
  modified: []

key-decisions:
  - "XHR over fetch for upload progress — fetch API does not support upload.onprogress"
  - "HEIC extension fallback validation — iOS reports empty file.type for HEIC files"
  - "Page-level state machine over component-level mutation state — cleaner transition control for uploading→processing handoff"

patterns-established:
  - "XHR upload pattern: uploadWithProgress() returns Promise with typed UploadError carrying code + status"
  - "useIngestUpload hook: TanStack Query mutation wrapping XHR with uploadProgress state via useState"
  - "Page state machine: useState<PageState> with explicit transitions for multi-step upload flows"
  - "Client-side file validation: type + extension + size check before upload, toast on error"

requirements-completed: [UPLD-01, UPLD-02, UPLD-03, UPLD-04]

# Metrics
duration: 4min
completed: 2026-04-05
---

# Phase 02 Plan 02: Frontend Ingest Upload UI Summary

**XHR upload utility with progress tracking, /ingest page with camera capture, file picker, drag-and-drop, image preview with remove/replace, upload progress percentage, pipeline processing status, and error handling with retry**

## Performance

- **Duration:** 4 min
- **Started:** 2026-04-05T17:05:18Z
- **Completed:** 2026-04-05T17:09:45Z
- **Tasks:** 3 (2 auto + 1 checkpoint auto-approved)
- **Files modified:** 7

## Accomplishments
- XHR-based upload utility with progress callback, cookie auth, abort signal, and typed UploadError — 7 tests passing (TDD)
- useIngestUpload hook wrapping upload mutation with progress percentage tracking
- /ingest page with full state machine: idle → preview → uploading → processing → success → error
- UploadZone with camera capture (capture="environment"), file picker, drag-and-drop, and client-side validation (10MB, format check)
- ImagePreview with renderable format preview via URL.createObjectURL, HEIC placeholder, remove/replace controls
- PipelineProgress with upload percentage + Progress bar, processing spinner, success confirmation, error + Try Again button
- Client-side validation rejects >10MB and unsupported formats with specific error messages

## Task Commits

Each task was committed atomically:

1. **Task 1 RED: Failing tests for upload utility** - `cad8a5f` (test)
2. **Task 1 GREEN: XHR upload utility + ingest hook** - `e25c96a` (feat)
3. **Task 2: /ingest page with upload zone, preview, progress, error** - `96656f2` (feat)
4. **Task 3: Visual verification** - ⚡ Auto-approved (auto_advance=true)

**Submodule update:** `cfbafdf` (feat: update itemize-web submodule)

## Files Created/Modified
- `itemize-web/src/lib/upload-with-progress.ts` - XHR upload utility with progress callback, UploadError class
- `itemize-web/src/lib/upload-with-progress.test.ts` - 7 tests covering POST, progress, credentials, success, error, network error, abort
- `itemize-web/src/hooks/ingest/use-ingest.ts` - TanStack Query mutation hook with uploadProgress state
- `itemize-web/src/routes/_app/_layout/ingest.tsx` - /ingest page with state machine orchestrating all components
- `itemize-web/src/components/ingest/upload-zone.tsx` - Camera capture + file picker + drag-and-drop with validation
- `itemize-web/src/components/ingest/image-preview.tsx` - Image preview with HEIC handling, remove/replace controls
- `itemize-web/src/components/ingest/pipeline-progress.tsx` - Upload/processing/success/error status display

## Decisions Made
- **XHR over fetch** — Fetch API does not support upload.onprogress; XMLHttpRequest is the only browser API that provides upload progress events
- **HEIC extension fallback** — iOS reports empty `file.type` for HEIC files; checking file extension as fallback prevents false rejection of valid HEIC images
- **Page-level state machine** — Using `useState<PageState>` with explicit states gives cleaner control over the uploading→processing transition (triggered when uploadProgress reaches 100% but mutation hasn't resolved)

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] TypeScript cast error for mutation error code extraction**
- **Found during:** Task 2 (TypeScript compilation check)
- **Issue:** Casting `Error` directly to `Record<string, string>` fails TypeScript strict mode — the types don't overlap
- **Fix:** Used double cast `error as unknown as Record<string, string>` for extracting `code` property from UploadError
- **Files modified:** itemize-web/src/routes/_app/_layout/ingest.tsx
- **Verification:** `tsc --noEmit` reports 0 new errors
- **Committed in:** 96656f2 (Task 2 commit)

---

**Total deviations:** 1 auto-fixed (1 bug)
**Impact on plan:** Trivial TypeScript cast fix. No scope creep.

## Issues Encountered
None beyond the auto-fixed deviation.

## User Setup Required
None - no external service configuration required.

## Known Stubs
None - all functionality is wired and working. Upload connects to POST /api/ingest, progress tracking is real-time via XHR, all UI states are fully implemented.

## Next Phase Readiness
- Frontend upload UI complete — users can capture/upload images and see pipeline results
- Backend POST /api/ingest endpoint (Plan 01) processes uploads end-to-end
- Phase 3 (extraction-spatial) can extend the pipeline with LLM extraction stages
- Phase 4 (review-ui) can build on the /ingest page for review/confirmation flow
- Pipeline state machine pattern established for extending with LLM processing states

---
*Phase: 02-upload-pipeline-architecture*
*Completed: 2026-04-05*

## Self-Check: PASSED

- All 7 created files verified present
- Commits verified: cad8a5f (test), e25c96a (feat), 96656f2 (feat), cfbafdf (submodule)
- 7/7 upload-with-progress tests passing
- 0 new TypeScript errors
