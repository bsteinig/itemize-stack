---
phase: "04-review-ui-item-creation"
plan: "01"
subsystem: "review-api-hooks"
tags: [graphql, resolvers, review-service, hooks, mutations, invalidation]
dependency_graph:
  requires: ["04-00"]
  provides: ["review-service", "review-resolvers", "pipeline-run-query", "accept-reject-mutations", "frontend-hooks"]
  affects: ["itemize-graphql/resolvers", "itemize-web/hooks", "invalidation-registry"]
tech_stack:
  added: []
  patterns: ["service-layer-between-resolver-and-repo", "vi.mock-repo-for-service-tests"]
key_files:
  created:
    - itemize-graphql/src/services/review/review-service.ts
    - itemize-web/src/hooks/ingest/use-pipeline-run.ts
    - itemize-web/src/hooks/ingest/use-accept-proposed-item.ts
    - itemize-web/src/hooks/ingest/use-reject-proposed-item.ts
    - itemize-web/src/hooks/ingest/use-accept-all-proposed-items.ts
  modified:
    - itemize-graphql/src/graphql/resolvers.ts
    - itemize-graphql/tests/unit/services/review.test.ts
    - itemize-web/src/lib/invalidation-registry.ts
    - itemize-web/src/lib/query-keys.ts
decisions:
  - "Service layer pattern: review-service.ts encapsulates multi-step transaction chain (category → location → item → entity_image → metadata → status update) keeping resolvers thin"
  - "Containers-first ordering in batch accept: sort isContainer=true items before children to establish parent real item IDs"
  - "Reject hook has no cache invalidation — only changes proposed item status, not inventory state"
  - "Strategy-based invalidation for accept mutations: broad invalidation of items/categories/locations/dashboard since accept can create any combination"
metrics:
  duration: "8min"
  completed: "2026-04-06T02:05:00Z"
  tasks: 2
  files: 9
---

# Phase 04 Plan 01: Review API & Frontend Hooks Summary

Review service with accept/reject/batch transaction chains, GraphQL resolvers for pipelineRun query + 3 mutations, and 4 TanStack Query hooks with extended invalidation registry.

## What Was Done

### Task 1: Review Service + GraphQL Resolvers (TDD)

**RED:** Converted 23 `it.todo()` stubs into 12 real unit tests with mocked repo functions covering:
- Accept: creates item from proposed item fields, applies user edits, creates new category/location, links entity_image, sets metadata
- Reject: updates status to rejected
- Batch accept: processes containers before children, skips non-pending items

**GREEN:** Implemented review service and resolvers:

**`review-service.ts`** — Three exported service functions:
- `acceptProposedItemService`: Full transaction chain — resolve category (existing or create new) → resolve location → createItem → createEntityImage with provenance 'ai_extraction' → set metadata values by matching extractedMetadata keys to definition keys → updateProposedItemStatus('accepted')
- `rejectProposedItemService`: findProposedItemById → updateProposedItemStatus('rejected')
- `acceptAllProposedItemsService`: Fetch all proposed items → filter to pending → sort containers first → iterate with parent ID mapping so child items get their container's real item ID as parentId

**Resolvers added to `resolvers.ts`:**
- `Query.pipelineRun`: auth + workspace membership check, returns pipeline run by ID
- `Mutation.acceptProposedItem`: delegates to acceptProposedItemService
- `Mutation.rejectProposedItem`: delegates to rejectProposedItemService
- `Mutation.acceptAllProposedItems`: delegates to acceptAllProposedItemsService
- `PipelineRun` type resolver: proposedItems (loaded from repo), itemCount (pending count), sourcePhotoUrl (computed URL)
- `ProposedItem` type resolver: thumbnailUrl, displayUrl (computed from cropImageKey), boundingBox/extractedMetadata/userEdits JSON parsing

### Task 2: Frontend Hooks + Invalidation Registry

**Query Keys:** Added `pipelineRunKeys` factory with `all()` and `detail(id)` methods.

**Invalidation Registry:** Extended `MutationType` union with `'acceptProposedItem' | 'acceptAllProposedItems'`. Both strategies invalidate `itemKeys.all()`, `categoryKeys.all()`, `locationKeys.all()`, `dashboardKeys.all()` — broad invalidation because accept can create items, categories, and locations.

**4 Hooks Created:**
- `usePipelineRun(id)`: useQuery hook with full PipelineRunData + ProposedItemData types
- `useAcceptProposedItem()`: useMutation hook with AcceptEdits interface
- `useRejectProposedItem()`: useMutation hook (no invalidation — reject doesn't affect inventory)
- `useAcceptAllProposedItems()`: useMutation batch accept with invalidation

## Deviations from Plan

None - plan executed exactly as written.

## Decisions Made

1. **Service-layer pattern** — review-service.ts sits between resolvers and repo functions, encapsulating the multi-step transaction chain. This keeps resolvers thin (3-4 lines each) and makes the business logic unit-testable with mocked repos.

2. **Containers-first batch processing** — acceptAllProposedItemsService sorts containers (isContainer=true) before children, building a proposedItemId→realItemId map. This ensures when a child references parentProposedItemId, the parent's real item ID is already available.

3. **No invalidation on reject** — rejectProposedItem only changes a proposed item's status. It doesn't create inventory entities, so no TanStack Query invalidation is needed. The review page will refetch the pipeline run directly.

4. **Broad invalidation on accept** — Both accept and acceptAll invalidate items/categories/locations/dashboard because accepting a proposed item can create any combination of these entities.

## Self-Check: PASSED

All 5 created files verified on disk. All 3 commits verified in git history (c2890a4 RED, 38e2ba8 GREEN, 05d62c9 frontend).
