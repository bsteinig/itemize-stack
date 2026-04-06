# Phase 4: Review UI & Item Creation - Context

**Gathered:** 2026-04-05
**Status:** Ready for planning

<domain>
## Phase Boundary

Users review, edit, and confirm AI-proposed items through a fast card-based triage interface that creates real inventory entries. This phase adds the review UI, the API layer for proposed items (GraphQL or REST), the item creation flow from accepted proposals, and enhanced pipeline progress display. This is the UX capstone — the phase that makes the entire image ingestion pipeline valuable.

Requirements: REVW-01, REVW-02, REVW-03, REVW-04, REVW-05, PIPE-01

</domain>

<decisions>
## Implementation Decisions

### Review layout & card design
- **D-01:** **Stacked vertical cards** — one proposed item per card, full width, scrollable list
- **D-02:** **Left thumbnail + right fields** — horizontal card layout with cropped thumbnail on the left and editable fields on the right
- **D-03:** **Original photo with bounding box overlay at top** — users see the full source photo with highlighted regions for each proposed item (REVW-05). Boxes highlight on hover/selection to show correspondence.
- **D-04:** **Container items as group headers** — when the LLM identified parent-child relationships (e.g., toolbox → tools), the container card acts as a section header with children visually nested/indented beneath it

### Inline editing interaction
- **D-05:** **Always-editable fields** — fields are live inputs from the start, no click-to-edit friction. Optimized for fast triage where most items need minor tweaks.
- **D-06:** **Searchable dropdown with "Create new"** — for category and location selection. Dropdown searches existing workspace categories/locations. When the LLM suggested a new one (e.g., "Power Tools"), it appears as a pre-filled "Create: Power Tools" option. A "Create new" action at the bottom allows manual entry.
- **D-07:** **All metadata fields shown** — display all fields from the matched category's metadata schema, pre-filled where the LLM extracted values, empty otherwise. User can fill in what the LLM missed.
- **D-08:** **Per-field confidence badges** — small badge/number (e.g., "87%") next to each extracted field. Helps users focus attention on low-confidence fields that may need correction.

### Accept/reject flow & batch actions
- **D-09:** **Accept button (primary) + dismiss X (secondary)** — each card has a prominent Accept button and a smaller dismiss/X icon for rejection. Biases toward acceptance (most LLM results are correct).
- **D-10:** **Sticky bar with "Accept All" + count** — sticky header or footer bar always visible during scroll, showing "Accept All (6 items)" with pending item count. Updates as items are individually accepted/rejected.
- **D-11:** **Collapse with visual state change + undo** — accepted/rejected cards collapse to a compact state (saves space) with a visual indicator of the action taken and an undo button. User can reverse decisions before final creation.
- **D-12:** **Light confirmation with 5s undo toast** — when items are accepted (individually or batch), a toast/banner appears: "6 items added to your inventory" with a brief undo window (~5 seconds). No modal confirmation.

### Pipeline-to-review transition
- **D-13:** **Review at `/ingest/:pipelineRunId`** — separate route under ingest, URL-addressable. The upload page (`/ingest`) handles upload + processing, then navigates to the review route on completion.
- **D-14:** **Multi-step stepper for pipeline progress (PIPE-01)** — horizontal step indicator: Uploading → Processing → Extracting → Ready. Visual active/completed/pending states per step. Replaces current simple spinner.
- **D-15:** **Auto-redirect after 1–2s success flash** — when pipeline reaches "Ready" and proposed items exist, show brief "Done! N items found" celebration, then auto-navigate to `/ingest/:pipelineRunId`
- **D-16:** **Empty state for zero items** — when pipeline completes with `completed_empty`, navigate to review route anyway and show: "No items found in this photo. Try a different angle or photo." with a "Try Again" button that returns to `/ingest`

### Agent's Discretion
- GraphQL types/queries vs REST endpoints for proposed items API
- Exact card component structure and styling
- Bounding box overlay implementation (canvas, SVG, or CSS)
- Stepper component implementation (existing shadcn or custom)
- How accepted items map to `createItem` calls (sequential vs bulk GraphQL mutation)
- Whether to create suggested new categories/locations automatically or prompt user
- Undo toast implementation details (optimistic vs pessimistic)
- How metadata field editing renders per field type (string → input, select → dropdown, boolean → toggle, etc.)
- How to query proposed items from frontend (polling, return in pipeline response, or separate fetch)
- Crop image URL construction for proposed item thumbnails
- Exact sticky bar positioning (header vs footer)
- Mobile responsive behavior for horizontal card layout

</decisions>

<specifics>
## Specific Ideas

- The review experience should feel like a fast triage — the bias is toward accepting items with minimal friction, not a careful form-filling exercise
- Cards should feel lightweight and scannable — don't make them look like heavy forms
- The original photo overlay is the "wow moment" — it visually connects the AI's work to the source image and builds trust
- Container grouping (parent + nested children) should visually communicate hierarchy without being overly complex — indentation or a subtle left border is enough
- The sticky "Accept All" bar should show the count of remaining pending items, updating in real-time as items are accepted/rejected
- The 5s undo toast is the safety net — it replaces the need for heavy confirmation modals
- The stepper should show enough detail to justify the 10–28s wait (users who see progress are more patient)
- When a suggested new category is accepted, the system needs to create the category first, then assign the item to it — this is an implementation detail for the agent

</specifics>

<canonical_refs>
## Canonical References

### Proposed items data layer (Phase 3)
- `itemize-graphql/src/db/schema.ts` — `proposedItems` table: name, description, categoryId, suggestedCategoryName, locationId, suggestedLocationName, parentProposedItemId, isContainer, confidence, boundingBox (JSONB), extractedMetadata (JSONB), cropImageKey, status (pending/accepted/rejected), userEdits (JSONB)
- `itemize-graphql/src/repo/proposed-items.ts` — CRUD: createProposedItem, createProposedItemsBulk, findProposedItemsByPipelineRunId, updateProposedItem, updateProposedItemStatus

### Pipeline infrastructure (Phase 2)
- `itemize-graphql/src/db/schema.ts` — `pipelineRuns` table: status (processing/completed/completed_empty/failed), currentStage, sourceImageKey, LLM metrics columns
- `itemize-graphql/src/repo/pipeline-runs.ts` — Pipeline run CRUD and status updates
- `itemize-graphql/src/services/pipeline/ingest-pipeline.ts` — Pipeline orchestration: validate → store → variants → extraction stages
- `itemize-graphql/src/routes/ingest.ts` — POST /api/ingest route (returns pipelineRunId on success)

### Current ingest frontend (Phase 2)
- `itemize-web/src/routes/_app/_layout/ingest.tsx` — Upload page with state machine (idle/preview/uploading/processing/success/error)
- `itemize-web/src/hooks/ingest/use-ingest.ts` — useIngestUpload mutation hook (returns pipelineRunId)
- `itemize-web/src/components/ingest/upload-zone.tsx` — Drag-and-drop + camera/file upload buttons
- `itemize-web/src/components/ingest/image-preview.tsx` — Image preview before submission
- `itemize-web/src/components/ingest/pipeline-progress.tsx` — Current progress display (to be replaced with multi-step stepper)

### Item creation patterns
- `itemize-web/src/hooks/items/use-create-item.ts` — Existing createItem mutation hook with GraphQL + cache invalidation
- `itemize-web/src/hooks/bulk-add/use-bulk-mutation.tsx` — Bulk mutation pattern for creating 5+ entities
- `itemize-web/src/lib/invalidation-registry.ts` — Centralized query cache invalidation
- `itemize-web/src/lib/query-keys.ts` — Query key factories for TanStack Query

### Image infrastructure (Phase 1)
- `itemize-graphql/src/services/image-storage/` — StorageProvider for serving crop images
- `itemize-graphql/src/routes/images.ts` — Auth-gated image serving route (crops served same way)
- `itemize-graphql/src/repo/entity-images.ts` — Entity-images CRUD (accepted items get real entity_images records)

### GraphQL API
- `itemize-graphql/src/graphql/schema.ts` — Type definitions (no pipeline/proposed types yet — this phase adds them)
- `itemize-graphql/src/graphql/resolvers.ts` — Resolvers (needs proposed items queries + item creation mutations)

### Frontend patterns
- `itemize-web/src/components/ui/` — shadcn/ui components (Button, Card, Input, Select, Badge, Progress, etc.)
- `itemize-web/src/types/base-entity.ts` — EntityType, Asset shared types
- `itemize-web/src/routes/_app/_layout/items/$id.tsx` — Item detail page (reference for how items display)

### Design reference
- `docs/context/itemize_design_doc.md` — Product design document

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- **proposed-items repo** (`src/repo/proposed-items.ts`) — Full CRUD ready: findByPipelineRunId, updateProposedItem, updateProposedItemStatus
- **useIngestUpload hook** (`src/hooks/ingest/use-ingest.ts`) — Returns pipelineRunId on success — key for navigating to review route
- **useCreateItem hook** (`src/hooks/items/use-create-item.ts`) — GraphQL createItem mutation — used to create real items from accepted proposals
- **useBulkMutation** (`src/hooks/bulk-add/use-bulk-mutation.tsx`) — Batch mutation pattern for creating multiple items efficiently
- **invalidationRegistry** (`src/lib/invalidation-registry.ts`) — Cache invalidation after item creation
- **PipelineProgress component** (`src/components/ingest/pipeline-progress.tsx`) — Current progress display, to be evolved into multi-step stepper
- **StorageProvider** (`src/services/image-storage/`) — Serve crop thumbnails via existing image route
- **entity-images repo** (`src/repo/entity-images.ts`) — Create entity_image records for accepted items' crop images

### Established Patterns
- **File-based routing** (TanStack Router) — New route at `_app/_layout/ingest/$pipelineRunId.tsx`
- **GraphQL mutations** — Frontend uses `graphqlClient.request()` with typed mutations
- **Repository pattern** — Backend data access via repo functions
- **DataLoader batching** — Efficient resolver data loading
- **Auth middleware** — Session cookie + workspace membership check on routes

### Integration Points
- **Ingest page → Review route** — After successful upload, navigate to `/ingest/:pipelineRunId` with the returned ID
- **Review route → proposed items API** — Fetch proposed items by pipeline run ID
- **Review route → image serving** — Serve crop thumbnails and original photo via existing `/api/images/` route
- **Accept action → item creation** — Create real items + entity_images records + optional new categories/locations
- **GraphQL schema** — New types needed: ProposedItem, PipelineRun (or REST alternative)

</code_context>

<deferred>
## Deferred Ideas

- Ingestion session history / past reviews (WKFL-01) — v2 requirement
- Undo/revert all items from a session (WKFL-02) — v2 requirement
- Re-process with different settings (WKFL-03) — v2 requirement
- Batch multi-image ingestion (BTCH-01, BTCH-02) — v2 requirement
- Gallery/carousel for proposed item crops — unnecessary for triage workflow
- Drag-to-reorder proposed items — no use case for v1
- Image annotation/markup on original photo overlay — out of scope per PROJECT.md
- Confidence-based auto-accept (skip review for high-confidence items) — future UX optimization
- Image display in inventory list views (thumbnails in table columns) — separate enhancement

</deferred>

---

*Phase: 04-review-ui-item-creation*
*Context gathered: 2026-04-05*
