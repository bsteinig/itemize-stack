# Phase 4: Review UI & Item Creation - Research

**Researched:** 2026-04-06
**Domain:** React UI (card-based triage), GraphQL API for proposed items, optimistic mutations, image overlay
**Confidence:** HIGH

## Summary

Phase 4 is a frontend-heavy phase that builds the review/triage UI, adds GraphQL API types for proposed items and pipeline runs, implements the "accept → create real item" flow, and enhances the pipeline progress display. The data layer (proposed_items table, pipeline_runs table, repo functions, crops, image storage) is fully built from Phases 1-3. This phase connects that backend to the user.

The primary technical challenges are: (1) building an efficient card-based triage UI with always-editable fields and accept/reject flow, (2) serving crop thumbnails and the original source photo through existing image infrastructure, (3) implementing the "accept → create category/location if needed → create item → create entity_image → update proposed_item status" transaction chain, and (4) bounding box overlay on the original photo with hover highlighting.

**Primary recommendation:** Use GraphQL for proposed items API (consistent with entire codebase), SVG overlay for bounding boxes (simplest, performant for 4-8 boxes), sonner's built-in `action` prop for undo toasts, CSS transitions for card collapse (no new animation library needed), and the existing `SearchableEntitySelect` as the reference pattern for category/location comboboxes with "Create new" additions.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Stacked vertical cards — one proposed item per card, full width, scrollable list
- **D-02:** Left thumbnail + right fields — horizontal card layout with cropped thumbnail on the left and editable fields on the right
- **D-03:** Original photo with bounding box overlay at top — users see the full source photo with highlighted regions for each proposed item. Boxes highlight on hover/selection to show correspondence.
- **D-04:** Container items as group headers — container card acts as a section header with children visually nested/indented beneath it
- **D-05:** Always-editable fields — fields are live inputs from the start, no click-to-edit friction
- **D-06:** Searchable dropdown with "Create new" — for category and location selection. Dropdown searches existing workspace categories/locations. LLM-suggested new ones appear as "Create: Power Tools" option. "Create new" action at bottom.
- **D-07:** All metadata fields shown — display all fields from matched category's metadata schema
- **D-08:** Per-field confidence badges — small badge/number next to each extracted field
- **D-09:** Accept button (primary) + dismiss X (secondary) per card
- **D-10:** Sticky bar with "Accept All" + count — always visible during scroll
- **D-11:** Collapse with visual state change + undo — accepted/rejected cards collapse to compact state
- **D-12:** Light confirmation with 5s undo toast — no modal confirmation
- **D-13:** Review at `/ingest/:pipelineRunId` — separate TanStack Router route
- **D-14:** Multi-step stepper for pipeline progress
- **D-15:** Auto-redirect after 1-2s success flash
- **D-16:** Empty state for zero items — "No items found" with "Try Again" button

### Agent's Discretion
- GraphQL types/queries vs REST endpoints for proposed items API
- Exact card component structure and styling
- Bounding box overlay implementation (canvas, SVG, or CSS)
- Stepper component implementation (existing shadcn or custom)
- How accepted items map to createItem calls (sequential vs bulk GraphQL mutation)
- Whether to create suggested new categories/locations automatically or prompt user
- Undo toast implementation details (optimistic vs pessimistic)
- How metadata field editing renders per field type
- How to query proposed items from frontend (polling, return in pipeline response, or separate fetch)
- Crop image URL construction for proposed item thumbnails
- Exact sticky bar positioning (header vs footer)
- Mobile responsive behavior for horizontal card layout

### Deferred Ideas (OUT OF SCOPE)
- Ingestion session history / past reviews (WKFL-01)
- Undo/revert all items from a session (WKFL-02)
- Re-process with different settings (WKFL-03)
- Batch multi-image ingestion (BTCH-01, BTCH-02)
- Gallery/carousel for proposed item crops
- Drag-to-reorder proposed items
- Image annotation/markup on original photo overlay
- Confidence-based auto-accept
- Image display in inventory list views
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| REVW-01 | User sees all proposed items with cropped thumbnails before any are created | GraphQL query `proposedItems(pipelineRunId)` + crop image serving route; cards with thumbnail left layout |
| REVW-02 | User can edit any extracted field before accepting | Always-editable form fields in card; category/location combobox with "Create new"; metadata field renderers |
| REVW-03 | User can accept or reject individual proposed items | Accept/reject mutations; optimistic UI updates; card collapse animation |
| REVW-04 | User can accept all proposed items at once (batch action) | Batch accept mutation; useBulkMutation for batched invalidation; sticky action bar |
| REVW-05 | User sees visual mapping of each proposed item to its region in the original photo | SVG bounding box overlay on source photo; hover/selection highlighting |
| PIPE-01 | User sees pipeline progress indicator | Multi-step stepper component replacing current PipelineProgress |
</phase_requirements>

## Standard Stack

### Core (already installed — no new dependencies needed)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| React | 19.0.0 | UI framework | Already in use |
| TanStack Router | (installed) | File-based routing, `/ingest/:pipelineRunId` route | Already in use |
| TanStack Query | (installed) | Server state, queries, mutations, optimistic updates | Already in use |
| shadcn/ui + Radix | 1.4.3 | Card, Badge, Button, Popover, Command, Collapsible, Progress | Already in use |
| sonner | 2.0.7 | Toast notifications with action buttons (undo) | Already in use |
| cmdk | 1.1.1 | Command palette / combobox (via shadcn Command) | Already in use |
| Tailwind CSS | 4.0.6 | Styling, transitions, responsive layout | Already in use |
| tw-animate-css | 1.3.6 | CSS animations | Already in use |
| graphql-request | 7.3.1 | GraphQL HTTP client | Already in use |
| Mercurius | 16.4.0 | GraphQL server | Already in use |
| Drizzle ORM | 0.44.6 | Database queries | Already in use |
| @iconify/react | 6.0.2 | Icon library | Already in use |

### No New Dependencies Required

This phase does **not** require any new npm packages. All needed functionality exists in the current stack:

- **Animations:** CSS transitions + tw-animate-css (already imported) — no framer-motion needed
- **Toasts with undo:** sonner 2.0.7 supports `action` prop on toasts
- **Combobox:** cmdk + Radix Popover (already wrapped as shadcn Command component)
- **Bounding box overlay:** SVG elements (built into React, no library needed)
- **Stepper:** Custom component using existing shadcn primitives (Badge, Progress)

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| SVG overlay | HTML Canvas | Canvas better for 100+ boxes, but SVG is simpler for 4-8 boxes and supports CSS hover/transitions natively |
| CSS transitions for collapse | framer-motion | Framer adds ~30KB, CSS transitions are sufficient for height collapse + opacity fade |
| Custom stepper | radix-ui Stepper | Radix doesn't ship a Stepper primitive; shadcn doesn't have one either. Custom from Badge/Progress is standard. |
| GraphQL for proposed items | REST endpoints | REST would work but breaks consistency with entire codebase; GraphQL allows single query for pipeline run + proposed items |

## Architecture Patterns

### Recommended Project Structure

```
itemize-web/src/
├── routes/_app/_layout/
│   ├── ingest.tsx                          # Existing upload page (modify: add redirect on success)
│   └── ingest.$pipelineRunId.tsx           # NEW: Review page route
├── hooks/ingest/
│   ├── use-ingest.ts                       # Existing upload hook
│   ├── use-pipeline-run.ts                 # NEW: Query pipeline run + proposed items
│   ├── use-accept-proposed-item.ts         # NEW: Accept single item mutation
│   ├── use-reject-proposed-item.ts         # NEW: Reject single item mutation
│   └── use-accept-all-proposed-items.ts    # NEW: Batch accept mutation
├── components/ingest/
│   ├── upload-zone.tsx                     # Existing
│   ├── image-preview.tsx                   # Existing
│   ├── pipeline-progress.tsx               # Existing (to be replaced/enhanced)
│   ├── pipeline-stepper.tsx                # NEW: Multi-step progress stepper
│   ├── review-page.tsx                     # NEW: Main review page orchestrator
│   ├── source-photo-overlay.tsx            # NEW: Original photo + SVG bounding boxes
│   ├── proposed-item-card.tsx              # NEW: Single proposed item card
│   ├── proposed-item-fields.tsx            # NEW: Editable field column
│   ├── category-location-combobox.tsx      # NEW: Searchable dropdown with "Create new"
│   ├── metadata-field-editor.tsx           # NEW: Per-type metadata field renderer
│   ├── confidence-badge.tsx                # NEW: Small confidence percentage badge
│   └── review-sticky-bar.tsx              # NEW: Sticky "Accept All" bar

itemize-graphql/src/
├── graphql/
│   ├── schema.ts                           # MODIFY: Add ProposedItem, PipelineRun types
│   └── resolvers.ts                        # MODIFY: Add proposed item queries/mutations
├── routes/
│   └── pipeline-images.ts                  # NEW: Serve crop thumbnails + source photo display variant
```

### Pattern 1: GraphQL API for Proposed Items

**What:** Expose proposed items and pipeline runs through the existing GraphQL API with types, queries, and mutations.

**When to use:** This phase — frontend needs to query proposed items and mutate their status.

**Recommendation:** Use GraphQL (not REST) for consistency with the entire codebase.

```graphql
# New types to add to schema.ts
type PipelineRun {
  id: ID!
  workspaceId: ID!
  status: PipelineStatus!
  currentStage: String!
  sourceImageKey: String
  originalFilename: String
  width: Int
  height: Int
  itemCount: Int!
  startedAt: String!
  completedAt: String
  proposedItems: [ProposedItem!]!
}

type ProposedItem {
  id: ID!
  pipelineRunId: ID!
  sortOrder: Int!
  name: String!
  description: String
  categoryId: ID
  suggestedCategoryName: String
  locationId: ID
  suggestedLocationName: String
  parentProposedItemId: ID
  isContainer: Boolean!
  confidence: String
  boundingBox: JSON
  extractedMetadata: JSON
  cropImageKey: String
  status: ProposedItemStatus!
  userEdits: JSON
  thumbnailUrl: String
  displayUrl: String
}

enum PipelineStatus {
  processing
  completed
  completed_empty
  failed
}

enum ProposedItemStatus {
  pending
  accepted
  rejected
}

# Query
pipelineRun(id: ID!): PipelineRun

# Mutations
acceptProposedItem(id: ID!, edits: AcceptProposedItemInput): AcceptedItemResult!
rejectProposedItem(id: ID!): ProposedItem!
acceptAllProposedItems(pipelineRunId: ID!): AcceptAllResult!
undoAcceptProposedItem(id: ID!): ProposedItem!
```

### Pattern 2: Crop Image Serving Route

**What:** A new Fastify route to serve crop thumbnails and source photo display variants for proposed items (which are not yet entity_images records).

**When to use:** The existing `/api/images/:id/:variant` route serves entity_images by ID. Proposed item crops are stored by key path, not as entity_image records. A new route is needed.

**Key insight:** Crop images are stored at `{workspaceId}/ingest/{pipelineRunId}/crops/{index}/thumbnail.webp` and `display.webp`. The source photo display variant is at `{workspaceId}/ingest/{pipelineRunId}/display.webp`. These need auth-gated serving.

```typescript
// New route: /api/pipeline-images/:pipelineRunId/source/:variant
// New route: /api/pipeline-images/:pipelineRunId/crop/:cropIndex/:variant
// Auth: session cookie + workspace membership (same as images.ts)
// Returns: image buffer with Cache-Control headers
```

**GraphQL computed fields:** The ProposedItem type should have computed `thumbnailUrl` and `displayUrl` fields that resolve to these route URLs, so the frontend doesn't need to construct URLs manually.

### Pattern 3: Accept → Create Transaction Chain

**What:** When a user accepts a proposed item, the backend must execute a multi-step creation sequence.

**Transaction steps (in order):**
1. If `suggestedCategoryName` is set and no `categoryId`: create new Category, get its ID
2. If `suggestedLocationName` is set and no `locationId`: create new Location, get its ID
3. Create Item (with name, description, categoryId, locationId, parentId, metadata)
4. Create EntityImage (link crop image to the new item with provenance: 'ai_extraction')
5. Set metadata values on the item (from extractedMetadata)
6. Update proposed_item status to 'accepted'

**All steps in a single resolver** — this is a backend transaction, not multiple client calls. The frontend sends one `acceptProposedItem` mutation.

**Important:** If user edited fields before accepting (D-05), the mutation should accept an `edits` input that overrides LLM-extracted values. The backend applies userEdits → original values to determine final item fields.

### Pattern 4: Optimistic UI with Undo Window

**What:** Cards collapse immediately on accept/reject (optimistic), with a 5-second undo window via sonner toast.

**Implementation approach — "pessimistic with delayed commit":**

1. User clicks Accept → card visually collapses immediately (local state change)
2. Show sonner toast with Undo action button (5s duration)
3. Start a 5-second timer
4. If user clicks Undo within 5s → restore card to pending state (no server call was made)
5. If 5s expires without undo → fire the actual `acceptProposedItem` mutation
6. On mutation success → update TanStack Query cache
7. On mutation error → restore card + show error toast

**Why this approach over true optimistic mutations:** The undo window means we shouldn't commit to the server immediately. Sending the mutation and then trying to "undo" a created item is much more complex (would need to delete the item, entity_image, potentially the category/location). Delaying the server call is simpler and matches the intent.

**For "Accept All":** Same pattern but batch — delay 5s, then fire all accept mutations via `useBulkMutation`.

### Pattern 5: Bounding Box Overlay (SVG)

**What:** SVG overlay on the source photo showing bounding boxes for each proposed item, with hover highlighting.

**Why SVG over Canvas:**
- 4-8 boxes is trivially handled by SVG
- CSS hover states work natively on SVG elements
- No need to manage a canvas rendering loop
- SVG scales perfectly with responsive image sizing

```tsx
// Pattern: Responsive SVG overlay
<div className="relative">
  <img src={sourcePhotoUrl} className="w-full" />
  <svg
    className="absolute inset-0 w-full h-full"
    viewBox={`0 0 ${imageWidth} ${imageHeight}`}
    preserveAspectRatio="xMidYMid meet"
  >
    {proposedItems.map((item) => (
      <rect
        key={item.id}
        x={item.boundingBox.x * imageWidth}
        y={item.boundingBox.y * imageHeight}
        width={item.boundingBox.width * imageWidth}
        height={item.boundingBox.height * imageHeight}
        className={cn(
          "fill-transparent stroke-2 cursor-pointer transition-all",
          hoveredId === item.id
            ? "stroke-primary fill-primary/10 stroke-[3]"
            : "stroke-white/70"
        )}
        onMouseEnter={() => setHoveredId(item.id)}
        onMouseLeave={() => setHoveredId(null)}
      />
    ))}
  </svg>
</div>
```

**Key:** Bounding box coordinates in the database are normalized (0-1 range). Multiply by image dimensions for SVG viewport coordinates. The SVG viewBox matches image dimensions so coordinates map 1:1.

### Pattern 6: Category/Location Combobox with "Create New"

**What:** A variant of the existing `SearchableEntitySelect` that adds "Create: {suggestedName}" and "Create new" options.

**Existing pattern to extend:** `itemize-web/src/components/ui/searchable-entity-select.tsx` already implements:
- Popover + Command (cmdk) combobox
- Debounced search with GraphQL
- Recent views fallback
- Selection with check icon

**What to add for this phase:**
1. Pre-filled "Create: Power Tools" option when LLM suggested a new category/location name
2. "Create new" action at bottom that opens inline name input
3. Return either an existing entity ID or a `{ create: name }` signal

**Recommendation:** Build a new `CategoryLocationCombobox` component specifically for the review context rather than modifying the generic `SearchableEntitySelect`. The review combobox has unique concerns (suggested names from LLM, temporary create-inline flow) that would overcomplicate the generic component.

### Pattern 7: Pipeline Stepper Component

**What:** Multi-step horizontal progress indicator replacing the current simple spinner.

**shadcn/ui does NOT have a Stepper component** — confirmed by checking the components list. Build a custom stepper using existing primitives (Badge for step indicators, Tailwind for connecting lines).

**Mapped stages for user display:**

| Internal Stage(s) | User-Facing Step | Icon |
|---|---|---|
| `validating`, `storing_original`, `generating_variants` | "Uploading" | lucide:upload |
| `identifying_items`, `cropping_items` | "Analyzing" | lucide:scan |
| `extracting_metadata`, `persisting_results` | "Extracting" | lucide:sparkles |
| `completed` | "Ready" | lucide:check-circle |

**Why 4 steps, not 7:** Users don't care about internal stages. The stepper should communicate progress at a meaningful level. 4 steps cover the entire pipeline in user-understandable terms.

### Anti-Patterns to Avoid
- **Don't use REST for proposed items:** The entire codebase uses GraphQL. Adding REST endpoints would create an inconsistent API surface and miss out on DataLoader batching.
- **Don't fire mutations immediately on accept then try to undo:** The undo window means the commitment should be delayed. Server-side undo is dramatically more complex.
- **Don't hand-roll a combobox:** Use cmdk (already installed as the Command component) for search/filter. It handles keyboard navigation, virtualization hints, and accessibility.
- **Don't modify the generic SearchableEntitySelect:** Build a review-specific combobox. The generic component's search-based API doesn't match the "here are LLM suggestions plus workspace entities" use case.
- **Don't poll for pipeline status from the review page:** The pipeline runs synchronously (10-28s). The upload page gets the result back from the POST, then navigates to the review page. The review page fetches proposed items directly — no polling needed.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Combobox with search | Custom dropdown with filter | cmdk (Command component) | Keyboard nav, accessibility, item scoring all handled |
| Toast with undo action | Custom notification system | sonner `toast()` with `action` prop | Already integrated, supports action buttons, auto-dismiss |
| Image serving with auth | Public static file serving | Fastify route with session + workspace check | Security: crop images are workspace-scoped |
| Query cache invalidation | Manual `queryClient.setQueryData` everywhere | `invalidationRegistry` + `useBulkMutation` | Established pattern, handles all entity relationships |
| Responsive image overlay | Canvas with resize listeners | SVG with viewBox + CSS `absolute inset-0` | SVG scales automatically, no JS resize handling |
| Collapsible card animation | JS-driven height animation | CSS `grid-template-rows: 0fr → 1fr` transition | Pure CSS, 60fps, no JS animation overhead |
| Form state for card fields | External form library | React `useState` per card (local component state) | Cards are independent; no cross-card validation needed |

**Key insight:** This project already has excellent infrastructure (invalidation registry, bulk mutation, sonner toasts, cmdk combobox, auth-gated image serving). The main work is wiring existing patterns to new UI components.

## Common Pitfalls

### Pitfall 1: Race Condition in Undo + Accept All

**What goes wrong:** User clicks "Accept All", then quickly clicks "Undo" on one card while the batch mutation is in-flight. The undo un-collapses the card, but the mutation still creates the item.

**Why it happens:** Undo modifies local state but doesn't cancel the in-flight mutation.

**How to avoid:** Use the "delayed commit" pattern. Don't fire mutations until after the 5s undo window closes. Maintain a local `pendingActions` map. When undo is clicked, remove from the map. When timer expires, fire mutations for remaining items only.

**Warning signs:** Items appearing in inventory that the user thought they rejected.

### Pitfall 2: Crop Image URLs Not Working

**What goes wrong:** Crop thumbnails show broken image icons because the serving route doesn't exist or the storage key format doesn't match.

**Why it happens:** Crop images are stored at `{workspaceId}/ingest/{pipelineRunId}/crops/{index}/{variant}.webp` but there's no route to serve them. The existing `/api/images/:id/:variant` route only serves entity_images by database ID.

**How to avoid:** Create a dedicated pipeline-images route early. Test it before building the UI. The route reads `cropImageKey` from the proposed_item record and appends `/{variant}.webp` to construct the storage key.

**Warning signs:** 404 errors in the browser console for image requests.

### Pitfall 3: Category/Location Creation Order Dependency

**What goes wrong:** An item is accepted with a suggested new category "Power Tools", but the category creation fails. The item is created without a category, or the whole operation fails messily.

**Why it happens:** The accept flow has dependencies: category must exist before item can reference it.

**How to avoid:** Wrap the entire accept flow in a try/catch. If category creation fails, don't create the item. Return a clear error message. The resolver should handle this atomically — create category → create location → create item → create entity_image → update proposed_item status. If any step fails, surface the specific error.

**Warning signs:** Items with null categoryId when a "Create: X" option was selected.

### Pitfall 4: TanStack Router File Naming for Dynamic Route

**What goes wrong:** The review page route doesn't work because the file is named wrong.

**Why it happens:** TanStack Router's file-based routing requires exact naming conventions. A route at `/ingest/:pipelineRunId` needs a file at `routes/_app/_layout/ingest.$pipelineRunId.tsx` (dot-separated, not slash-separated or bracket-separated).

**How to avoid:** The file MUST be named `ingest.$pipelineRunId.tsx` in `routes/_app/_layout/`. Run the TanStack Router codegen (`pnpm --filter itemize-web run dev` starts the Vite dev server which auto-generates `routeTree.gen.ts`) to verify the route appears.

**Warning signs:** 404 on `/ingest/{uuid}` navigation.

### Pitfall 5: Bounding Box Coordinate Mismatch

**What goes wrong:** Bounding boxes appear offset or at wrong positions on the source photo.

**Why it happens:** The LLM returns normalized coordinates (0-1 range). If the SVG viewBox doesn't match the actual image dimensions, or if the image is displayed at a different aspect ratio, boxes will be misaligned.

**How to avoid:** Store original image dimensions in `pipelineRuns` (already done: `width` and `height` columns). Use those dimensions as the SVG `viewBox`. Ensure the image and SVG have matching aspect ratios via `object-fit: contain` on the image and `preserveAspectRatio="xMidYMid meet"` on the SVG.

**Warning signs:** Boxes appearing in the wrong positions, especially on images with different aspect ratios.

### Pitfall 6: Large Metadata Schema Bloat

**What goes wrong:** A category with 20 metadata definitions makes the proposed item card extremely long and hard to triage.

**Why it happens:** D-07 says "all metadata fields shown" — but the LLM may only extract 3-4 fields, and the schema may define 20.

**How to avoid:** Show all fields but visually prioritize: fields WITH extracted values at top (with confidence badges), empty fields collapsed/dimmed below a "More fields" toggle. This satisfies D-07 while keeping the triage fast.

**Warning signs:** Cards that are taller than the viewport, requiring excessive scrolling.

### Pitfall 7: Missing Query Key Invalidation After Accept

**What goes wrong:** After accepting items, the inventory list still shows the old count/data. User navigates to items list and doesn't see the new items.

**Why it happens:** The accept mutation creates items but doesn't invalidate the item list queries.

**How to avoid:** Register new mutation types in `invalidation-registry.ts`: `acceptProposedItem` and `acceptAllProposedItems`. These should invalidate `itemKeys.list(workspaceId)`, `categoryKeys.list(workspaceId)` (if new category created), `locationKeys.list(workspaceId)` (if new location created), and `dashboardKeys.*`. Use `useBulkMutation` for batch accept to consolidate invalidations.

**Warning signs:** Stale item counts on dashboard, items not appearing in list views.

## Code Examples

### Sonner Toast with Undo Action

```typescript
// Source: sonner documentation — toast with action button
import { toast } from 'sonner';

function showUndoToast(itemName: string, onUndo: () => void) {
  toast.success(`${itemName} added to inventory`, {
    duration: 5000,
    action: {
      label: 'Undo',
      onClick: onUndo,
    },
  });
}

// For batch accept
function showBatchUndoToast(count: number, onUndo: () => void) {
  toast.success(`${count} items added to inventory`, {
    duration: 5000,
    action: {
      label: 'Undo',
      onClick: onUndo,
    },
  });
}
```

### CSS Card Collapse Animation (no JS animation library)

```css
/* Using CSS grid trick for smooth height animation */
.card-wrapper {
  display: grid;
  grid-template-rows: 1fr;
  transition: grid-template-rows 300ms ease, opacity 200ms ease;
}

.card-wrapper.collapsed {
  grid-template-rows: 0fr;
  opacity: 0;
}

.card-wrapper > .card-inner {
  overflow: hidden;
}
```

```tsx
// React usage
function ProposedItemCard({ item, status }: Props) {
  const isCollapsed = status === 'accepted' || status === 'rejected';

  return (
    <div className={cn(
      "grid transition-all duration-300 ease-in-out",
      isCollapsed ? "grid-rows-[0fr] opacity-0" : "grid-rows-[1fr] opacity-100"
    )}>
      <div className="overflow-hidden">
        {/* Card content */}
      </div>
    </div>
  );
}
```

### Delayed Commit Pattern for Undo Window

```typescript
// Pattern: Delay mutation until undo window expires
function useDelayedAccept() {
  const pendingTimers = useRef<Map<string, NodeJS.Timeout>>(new Map());
  const acceptMutation = useAcceptProposedItem();

  const scheduleAccept = useCallback((itemId: string, edits: any) => {
    const timer = setTimeout(() => {
      pendingTimers.current.delete(itemId);
      acceptMutation.mutate({ id: itemId, edits });
    }, 5000);
    pendingTimers.current.set(itemId, timer);
  }, [acceptMutation]);

  const cancelAccept = useCallback((itemId: string) => {
    const timer = pendingTimers.current.get(itemId);
    if (timer) {
      clearTimeout(timer);
      pendingTimers.current.delete(itemId);
    }
  }, []);

  // Cleanup on unmount
  useEffect(() => {
    return () => {
      pendingTimers.current.forEach((timer) => clearTimeout(timer));
    };
  }, []);

  return { scheduleAccept, cancelAccept };
}
```

### GraphQL Resolver Pattern: Accept Proposed Item

```typescript
// Pattern: Multi-step accept in single resolver
acceptProposedItem: async (_parent, args, context) => {
  requireAuth(context.auth);
  const proposedItem = await findProposedItemById(args.id);
  if (!proposedItem) throw new Error('Proposed item not found');

  const pipelineRun = await findPipelineRunById(proposedItem.pipelineRunId);
  await requireRole(context.auth, pipelineRun.workspaceId, 'member');

  // Apply user edits over extracted data
  const finalName = args.edits?.name ?? proposedItem.name;
  const finalDescription = args.edits?.description ?? proposedItem.description;

  // Step 1: Resolve or create category
  let categoryId = args.edits?.categoryId ?? proposedItem.categoryId;
  if (!categoryId && (args.edits?.newCategoryName || proposedItem.suggestedCategoryName)) {
    const catName = args.edits?.newCategoryName ?? proposedItem.suggestedCategoryName;
    const newCat = await createCategoryRepo({ /* ... */ name: catName });
    categoryId = newCat.id;
  }

  // Step 2: Resolve or create location (same pattern)
  // Step 3: Create item
  // Step 4: Create entity_image from crop
  // Step 5: Set metadata values
  // Step 6: Update proposed_item status to 'accepted'

  return { item, proposedItem };
}
```

### TanStack Router Dynamic Route

```typescript
// File: routes/_app/_layout/ingest.$pipelineRunId.tsx
import { createFileRoute } from '@tanstack/react-router';

export const Route = createFileRoute('/_app/_layout/ingest/$pipelineRunId')({
  component: ReviewPage,
});

function ReviewPage() {
  const { pipelineRunId } = Route.useParams();
  // Fetch pipeline run + proposed items
  // Render review UI
}
```

### Navigate from Upload to Review

```typescript
// In ingest.tsx — modify success handler
import { useNavigate } from '@tanstack/react-router';

const navigate = useNavigate();

// In handleSubmit success callback:
mutate(
  { file: selectedFile, workspaceId: activeWorkspace.id },
  {
    onSuccess: (result) => {
      setPageState('success');
      // Auto-redirect after 1-2s flash (D-15)
      setTimeout(() => {
        navigate({
          to: '/ingest/$pipelineRunId',
          params: { pipelineRunId: result.pipelineRunId },
        });
      }, 1500);
    },
    onError: () => setPageState('error'),
  }
);
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| framer-motion for all animations | CSS `grid-template-rows` transition for collapse | 2024+ | No JS dependency, 60fps, simpler code |
| Custom confirmation modals | Toast with action (undo) pattern | 2023+ | Less friction, faster workflows |
| REST endpoints per entity | GraphQL unified schema | Project convention | Consistent API surface |
| onClick-to-edit forms | Always-editable inline fields | UX trend 2024+ | Faster triage, less friction |

**Deprecated/outdated:**
- `react-spring` for animations — unnecessary when CSS transitions handle the use case
- Confirmation modals for destructive actions — replaced by undo patterns in modern UX
- Separate detail pages for review — inline card editing is the standard for triage/bulk workflows

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Vitest 3.2.4 (backend) / 3.0.5 (frontend) |
| Config file | `itemize-graphql/vitest.config.ts`, `itemize-web/vite.config.ts` |
| Quick run command | `cd itemize-graphql && pnpm vitest run --reporter=verbose` |
| Full suite command | `cd itemize-graphql && pnpm vitest run && cd ../itemize-web && pnpm vitest run` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| REVW-01 | proposedItems query returns items with crop URLs | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ Wave 0 |
| REVW-02 | acceptProposedItem applies user edits | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ Wave 0 |
| REVW-03 | accept/reject update proposed_item status | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ Wave 0 |
| REVW-04 | acceptAll creates items for all pending proposals | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ Wave 0 |
| REVW-05 | bounding box data flows from proposedItem to frontend | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ Wave 0 |
| PIPE-01 | pipeline progress stages map correctly | unit | `cd itemize-graphql && pnpm vitest run tests/unit/services/pipeline.test.ts -x` | ✅ (partial) |

### Sampling Rate
- **Per task commit:** `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x`
- **Per wave merge:** `cd itemize-graphql && pnpm vitest run && cd ../itemize-web && pnpm vitest run`
- **Phase gate:** Full suite green before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `tests/unit/services/review.test.ts` — covers REVW-01 through REVW-05 (accept flow, reject, batch, edits, crop URLs)
- [ ] Test fixtures: proposed items with various states (pending, with/without suggested categories, with/without bounding boxes)

## Open Questions

1. **How should the source photo display variant be served?**
   - What we know: The source photo's display variant is stored at `{workspaceId}/ingest/{pipelineRunId}/display.webp`. The original raw is also available.
   - What's unclear: Whether to add it to the existing entity_images table (it's not an entity yet) or serve it through the new pipeline-images route.
   - Recommendation: Serve through the new pipeline-images route. The source photo belongs to the pipeline run, not an entity. Creating a route `/api/pipeline-images/:pipelineRunId/source/:variant` keeps it clean.

2. **Should parent-child (container) items be created with real parent-child relationships?**
   - What we know: `proposedItems` has `parentProposedItemId` linking containers to contents. Real items have a `parentId` field.
   - What's unclear: When accepting a container + its children, should children's `parentId` point to the newly created container item?
   - Recommendation: Yes. Accept the container first (to get its real item ID), then accept children with `parentId` = container's item ID. The batch accept should handle this ordering automatically.

3. **What happens when a user changes the category on a proposed item that has metadata fields from the original category?**
   - What we know: Metadata fields are tied to category metadata definitions. Changing category means the metadata fields may not match.
   - What's unclear: Should we clear metadata, try to re-map, or just show the new category's empty schema?
   - Recommendation: When category changes, clear extracted metadata for that item and show the new category's metadata schema (empty). This is the simplest correct behavior. The LLM's metadata was specific to the original category.

## Sources

### Primary (HIGH confidence)
- **Codebase analysis** — Full read of existing patterns: `SearchableEntitySelect`, `useCreateItem`, `useBulkMutation`, `invalidationRegistry`, `graphql/schema.ts`, `graphql/resolvers.ts`, `proposed-items.ts` repo, `pipeline-runs.ts` repo, `crop-service.ts`, `image routes`, TanStack Router file-based routing
- **sonner 2.0.7** — Built-in `action` prop on toasts confirmed by package.json + existing Toaster component
- **cmdk 1.1.1** — Command/combobox component already integrated as shadcn Command
- **Database schema** — proposedItems table, pipelineRuns table, entityImages table confirmed in `schema.ts`

### Secondary (MEDIUM confidence)
- **CSS grid-template-rows transition** — Well-documented CSS technique for animating height from 0 to auto, widely supported in modern browsers
- **SVG viewBox for responsive overlay** — Standard SVG technique, no library needed

### Tertiary (LOW confidence)
- None — all recommendations are based on existing codebase patterns and verified library APIs

## Metadata

**Confidence breakdown:**
- Standard stack: **HIGH** — no new dependencies, everything already installed and in use
- Architecture: **HIGH** — patterns directly extend existing codebase patterns (GraphQL, repo, hooks, invalidation)
- Pitfalls: **HIGH** — identified from actual codebase analysis (storage key formats, route naming, coordinate systems)
- UI patterns: **HIGH** — SVG overlay and CSS transitions are well-understood techniques

**Research date:** 2026-04-06
**Valid until:** 2026-05-06 (stable patterns, no fast-moving dependencies)
