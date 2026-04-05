# Phase 2: Upload & Pipeline Architecture - Context

**Gathered:** 2026-04-05
**Status:** Ready for planning

<domain>
## Phase Boundary

Users can get images into the system via camera capture or file upload. The frontend provides a dedicated upload page with preview, progress feedback, and validation. The backend receives the image, processes it through a staged pipeline (validate → store original → generate variants), and persists intermediate state so failures don't require re-upload. This phase does NOT include LLM extraction or segmentation — those come in Phase 3.

Requirements: UPLD-01, UPLD-02, UPLD-03, UPLD-04, UPLD-05, PIPE-02, PIPE-03

</domain>

<decisions>
## Implementation Decisions

### Upload entry point UX
- **D-01:** **Dedicated page** (e.g., `/ingest`) for the full photo-to-inventory workflow — not a modal or sidebar action
- **D-02:** **Two explicit buttons** — "Take Photo" (camera capture) and "Upload File" (file picker), side by side
- **D-03:** **Drag-and-drop support** on desktop, following the existing `ImportModal` pattern
- **D-04:** **10MB maximum file size** — covers most phone photos (2-8MB typical)

### Upload feedback and preview
- **D-05:** **Inline preview** replaces the upload area on the same page, with a "Submit" button below
- **D-06:** **Spinner with percentage text** for upload progress — "Uploading... 67%"
- **D-07:** User can **remove/replace** the selected image before submitting
- **D-08:** After submission, user **stays on upload page** with inline pipeline progress ("Processing... Generating variants...")

### Pipeline state model
- **D-09:** **Dedicated `pipeline_runs` table** — tracks each ingestion session with status, stage, timestamps, and error info
- **D-10:** **Synchronous in-request processing** — upload endpoint blocks until processing completes (10-28s acceptable based on POC)
- **D-11:** Pipeline stages at **agent's discretion** — define stages appropriate for Phase 2's validate → store → generate variants scope
- **D-12:** **Original image saved immediately** on upload — variants can be regenerated from it if processing fails later (PIPE-03 compliance)

### Failure recovery UX
- **D-13:** **Inline error on upload page** with clear message and "Try Again" option
- **D-14:** **Client-side validation before upload** — check format (JPEG, PNG, WebP, HEIC) and size (≤10MB) in the browser, reject immediately without uploading
- **D-15:** **Manual retry** on pipeline failure — show error with "Try Again" button, no auto-retry
- **D-16:** **Specific, helpful error messages** — e.g., "This image is 15MB. Maximum size is 10MB." or "HEIC files from iPhones are supported, but this file appears corrupt."

### Agent's Discretion
- Pipeline stage names and granularity for Phase 2
- Upload page layout and visual design
- Exact progress text/states during pipeline processing
- HTTP endpoint design (REST route vs GraphQL mutation for upload)
- HEIC-to-JPEG/WebP server-side conversion approach
- Whether to show image metadata (dimensions, size) in preview
- Error message copy for each specific failure case

</decisions>

<specifics>
## Specific Ideas

- The upload page should feel like a focused, single-purpose experience — not cluttered with other navigation
- "Take Photo" should feel native on mobile (open camera directly), "Upload File" opens the system file picker
- Pipeline progress should give the user confidence something is happening during the 10-28s processing time
- Error messages should be actionable — tell the user what to do, not just what went wrong
- The `pipeline_runs` table should be designed with Phase 3 in mind (LLM extraction stages will be added)

</specifics>

<canonical_refs>
## Canonical References

### Existing upload patterns
- `itemize-graphql/src/routes/workspace-transfer.ts` — Existing `@fastify/multipart` file upload with size limits, file parsing, auth checks. Direct precedent for the image upload route.
- `itemize-web/src/components/workspace/import-modal.tsx` — Existing drag-and-drop file input with preview state. Pattern to follow for the upload page.

### Image storage (Phase 1 foundation)
- `itemize-graphql/src/services/image-storage/types.ts` — StorageProvider interface (store/retrieve/delete/exists)
- `itemize-graphql/src/services/image-storage/local-provider.ts` — LocalStorageProvider for filesystem
- `itemize-graphql/src/services/image-processing.ts` — Sharp variant generation (original + thumbnail + display WebP)
- `itemize-graphql/src/repo/entity-images.ts` — Entity-images CRUD repository
- `itemize-graphql/src/db/schema.ts` — entityImages table with provenance tracking

### POC reference
- `scripts/image-poc/` — Validated pipeline spike. Relevant for processing patterns and timing expectations.

### Design guidelines
- `itemize-web/DESIGN_GUIDELINES.md` — UI patterns and design system
- `docs/context/itemize_design_doc.md` — Product design document

### Project requirements
- `.planning/REQUIREMENTS.md` — UPLD-01 through UPLD-05, PIPE-02, PIPE-03

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- **@fastify/multipart** (already a dependency) — File upload handling in `workspace-transfer.ts`, can be reused/extended for image uploads
- **ImportModal drag-and-drop** (`itemize-web/src/components/workspace/import-modal.tsx`) — Drag state management, file input ref, onDrop handler
- **StorageProvider** (`src/services/image-storage/`) — Phase 1's storage abstraction, ready to receive uploads
- **processImageVariants** (`src/services/image-processing.ts`) — Sharp-based variant generation, ready to be called from upload pipeline
- **entity-images repo** (`src/repo/entity-images.ts`) — CRUD operations for creating image records after processing

### Established Patterns
- **Fastify route registration** — Routes in `src/routes/`, registered in `src/index.ts`
- **Auth middleware** — Session cookie check + workspace membership (see `workspace-transfer.ts` and `images.ts` from Phase 1)
- **File-based routing** (frontend) — TanStack Router in `src/routes/`, new page at `_app/_layout/ingest.tsx`
- **Validation with Zod** — Backend schemas in `src/validation/schemas.ts`

### Integration Points
- **Upload route** → StorageProvider.store() for saving original immediately
- **Upload route** → processImageVariants() for generating thumbnails
- **Upload route** → entity-images repo for creating DB records
- **Frontend** → new REST endpoint via fetch (not GraphQL — file upload is better suited to multipart)
- **pipeline_runs table** → new Drizzle schema, new repo, new migration

</code_context>

<deferred>
## Deferred Ideas

- Batch/multi-image upload in one session — v2 requirement (BTCH-01, BTCH-02)
- Image quality warnings (blurry, dark) before processing — v2 requirement (QUAL-03)
- EXIF GPS data extraction for location inference — v2 requirement (QUAL-02)
- WebSocket/SSE for real-time pipeline progress — can upgrade from polling if synchronous approach feels too slow

</deferred>

---

*Phase: 02-upload-pipeline-architecture*
*Context gathered: 2026-04-05*
