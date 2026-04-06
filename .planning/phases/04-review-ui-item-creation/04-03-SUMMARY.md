---
phase: 04-review-ui-item-creation
plan: 03
subsystem: ui
tags: [react, tanstack-router, cmdk, sonner, svg, review-ui, combobox]

requires:
  - phase: 04-01
    provides: "GraphQL hooks (usePipelineRun, useAcceptProposedItem, useRejectProposedItem, useAcceptAllProposedItems) and query key invalidation"
  - phase: 04-02
    provides: "PipelineStepper component and ingest page with auto-redirect to review route"
provides:
  - "Complete review page at /ingest/:pipelineRunId with 9 components"
  - "Source photo SVG bounding box overlay with bidirectional hover"
  - "Proposed item cards with always-editable fields and collapse animation"
  - "Category/location combobox with LLM-suggested 'Create: name' and 'Create new...'"
  - "Metadata field editor with per-type inputs and show more/fewer toggle"
  - "Accept/reject flow with 5s delayed commit and undo toasts"
  - "Accept All sticky bottom bar"
  - "ConfidenceBadge component for color-coded confidence display"
affects: []

tech-stack:
  added: []
  patterns:
    - "Delayed commit pattern: optimistic UI + setTimeout + undo toast cancels timer before mutation fires"
    - "SVG overlay on photos: viewBox scaling with preserveAspectRatio for responsive bounding boxes"
    - "CSS grid-rows-[0fr/1fr] for smooth collapse animations"
    - "Container grouping: items sorted into parent/child groups for visual hierarchy"

key-files:
  created:
    - itemize-web/src/routes/_app/_layout/ingest.$pipelineRunId.tsx
    - itemize-web/src/components/ingest/review-page.tsx
    - itemize-web/src/components/ingest/source-photo-overlay.tsx
    - itemize-web/src/components/ingest/proposed-item-card.tsx
    - itemize-web/src/components/ingest/proposed-item-fields.tsx
    - itemize-web/src/components/ingest/category-location-combobox.tsx
    - itemize-web/src/components/ingest/metadata-field-editor.tsx
    - itemize-web/src/components/ingest/confidence-badge.tsx
    - itemize-web/src/components/ingest/review-sticky-bar.tsx
  modified:
    - itemize-web/src/routeTree.gen.ts

key-decisions:
  - "All 9 components created as separate files for clear responsibility boundaries"
  - "Delayed commit pattern with 5s window: optimistic state change → setTimeout → undo cancels timer"
  - "CategoryLocationCombobox is a new dedicated component (not modifying SearchableEntitySelect)"
  - "MetadataFieldEditor shows first 3 fields with show more/fewer toggle per Research pitfall guidance"
  - "shouldFilter={false} on Command for category/location — manual filtering preserves 'Create:' items"

patterns-established:
  - "Delayed commit with undo: set local state → setTimeout(mutation, 5000) → toast with undo clears timer"
  - "SVG bounding box overlay: rect elements with viewBox coordinates, hover/click connected to card list"
  - "Container grouping: items filtered into containers/children/orphans, containers rendered as group headers with indented children"

requirements-completed: [REVW-01, REVW-02, REVW-03, REVW-04, REVW-05]

duration: 4min
completed: 2026-04-06
---

# Phase 4 Plan 3: Review Page UI Summary

**Complete review page with source photo SVG overlay, editable proposed item cards, category/location combobox with LLM suggestions, accept/reject with 5s undo toasts, and sticky Accept All bar**

## Performance

- **Duration:** 4 min
- **Started:** 2026-04-06T02:08:37Z
- **Completed:** 2026-04-06T02:12:50Z
- **Tasks:** 3 (2 auto + 1 auto-approved checkpoint)
- **Files created:** 9

## Accomplishments
- Complete review page at `/ingest/:pipelineRunId` rendering proposed items from pipeline
- Source photo with SVG bounding box overlay and bidirectional hover highlighting between photo and cards
- Always-editable fields (name, description, category, location, metadata) with confidence badges
- Category/location combobox with workspace entity search, "Create: {suggested name}", and "Create new…"
- Accept/reject flow with immediate card collapse animation and 5s undo window before mutation fires
- Accept All sticky bottom bar with pending count and batch accept
- Container item grouping: containers as group headers with children indented 32px
- Loading skeleton, error state, and empty state per UI-SPEC copywriting contract

## Task Commits

Each task was committed atomically:

1. **Task 1: Review route + ReviewPage + SourcePhotoOverlay + ProposedItemCard + ConfidenceBadge** — `8fd23b5` (feat)
2. **Task 2: ProposedItemFields + CategoryLocationCombobox + MetadataFieldEditor + ReviewStickyBar** — `b626fcf` (feat)
3. **Task 3: Visual verification** — ⚡ Auto-approved (auto_advance mode)

## Files Created/Modified
- `itemize-web/src/routes/_app/_layout/ingest.$pipelineRunId.tsx` — TanStack Router route for review page
- `itemize-web/src/components/ingest/review-page.tsx` — Main orchestrator: data fetching, state management, accept/reject handlers, layout
- `itemize-web/src/components/ingest/source-photo-overlay.tsx` — Source photo with SVG bounding box overlay
- `itemize-web/src/components/ingest/proposed-item-card.tsx` — Single item card with thumbnail, fields, and collapse animation
- `itemize-web/src/components/ingest/proposed-item-fields.tsx` — Always-editable field column with confidence badges
- `itemize-web/src/components/ingest/category-location-combobox.tsx` — cmdk-based searchable dropdown with create options
- `itemize-web/src/components/ingest/metadata-field-editor.tsx` — Per-type metadata inputs with show more/fewer toggle
- `itemize-web/src/components/ingest/confidence-badge.tsx` — Color-coded confidence percentage badge
- `itemize-web/src/components/ingest/review-sticky-bar.tsx` — Fixed bottom bar with pending count and Accept All
- `itemize-web/src/routeTree.gen.ts` — Auto-generated route tree updated with new route

## Decisions Made
- **CategoryLocationCombobox as dedicated component:** Rather than modifying generic SearchableEntitySelect, created a purpose-built combobox with "Create:" suggestions and inline create. Keeps separation of concerns.
- **shouldFilter={false} on Command:** Manual filtering preserves the "Create: {name}" items that cmdk's built-in filter would hide when typing different search terms.
- **Show first 3 metadata fields:** Following Research pitfall guidance, avoids overwhelming cards with too many fields. Users can expand to see all.
- **Delayed commit pattern:** setTimeout(5000) between optimistic state and mutation call. Timer reference stored in useRef Map, undo clears timer and restores state. Clean pattern for reversible actions.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Removed unused imports in review-page.tsx**
- **Found during:** Task 1
- **Issue:** `cn` and `PipelineRunData` imported but not used, causing TS6133 errors
- **Fix:** Removed unused imports
- **Files modified:** `itemize-web/src/components/ingest/review-page.tsx`
- **Committed in:** `8fd23b5`

---

**Total deviations:** 1 auto-fixed (1 bug)
**Impact on plan:** Minor cleanup, no scope change.

## Issues Encountered
None

## Known Stubs
None — all components are fully wired to data sources via hooks created in Plan 04-01.

## User Setup Required
None — no external service configuration required.

## Next Phase Readiness
- Complete review page UI is built and type-checks cleanly
- All 9 components connect to GraphQL hooks from Plan 04-01
- End-to-end flow ready: upload → pipeline stepper → auto-redirect → review → accept/reject → items created
- This is the final plan in Phase 4; the image ingestion pipeline milestone is functionally complete

---
*Phase: 04-review-ui-item-creation*
*Completed: 2026-04-06*
