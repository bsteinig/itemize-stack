# Phase 1: Image Storage Foundation - Context

**Gathered:** 2026-04-04
**Status:** Ready for planning

<domain>
## Phase Boundary

Entities in the inventory (items, categories, locations) can have associated images that are stored, served via URLs, and displayed in existing views. This phase introduces the image data model, storage layer, serving infrastructure, and display in the item detail page. No upload UI — images are stored programmatically (preparing for Phase 2's upload pipeline).

Requirements: IMGS-01, IMGS-02, IMGS-03, IMGS-04

</domain>

<decisions>
## Implementation Decisions

### Image display in views
- **D-01:** Images appear only on the **item detail page** in Phase 1 — no images in list/table views
- **D-02:** Images are shown at the **top of the Metadata card**, before metadata fields
- **D-03:** When an item has no images, the Metadata card shows as-is — **no placeholder or empty state**

### Image-entity relationship
- **D-04:** **Multiple images per entity** — schema supports a gallery from the start
- **D-05:** **Explicit `primary` flag** — one image per entity marked as primary, shown as the representative image in the Metadata card
- **D-06:** **Schema for all three entity types** (items, categories, locations), but **UI only for items** in Phase 1
- **D-07:** **Track image provenance** — the entity_images table records where each image came from (e.g., "user_upload", "ai_extraction") for future display/filtering

### Storage and URL strategy
- **D-08:** **Local filesystem** for v1 — images stored at a local path (e.g., `./data/images/`), gitignored
- **D-09:** **Auth-gated Fastify route** for serving — session cookie required, no presigned URLs for v1
- **D-10:** **Storage abstraction layer** — design so S3-compatible backends can be swapped in later without changing callers
- **D-11:** S3/MinIO deferred — will be added when moving to production or when presigned URLs become necessary

### Image variants and sizing
- **D-12:** **Two generated variants** — thumbnail (~200px max dimension) + display (~800px max dimension)
- **D-13:** **Original image always retained** alongside generated variants (for future regeneration)
- **D-14:** **Preserve aspect ratio** — fit within max dimensions, no cropping
- **D-15:** Output format at **agent's discretion** (researcher/planner decide based on browser support and compression)

### Agent's Discretion
- Output image format (WebP, JPEG, etc.)
- Exact thumbnail and display dimensions
- File path structure on disk (flat vs nested by entity type/workspace)
- Database migration strategy (new table vs alter existing)
- Error handling for corrupt/unreadable images
- Loading skeleton or spinner design while images load

</decisions>

<specifics>
## Specific Ideas

- Images in the Metadata card should feel like a natural extension of the existing card — not a separate section bolted on
- When multiple images exist, only the primary image shows in the Metadata card for Phase 1 (gallery view can come later)
- The provenance field should use clear enum values that the Phase 2+ pipeline can write to

</specifics>

<canonical_refs>
## Canonical References

### Data model and schema
- `itemize-graphql/src/db/schema.ts` — Existing entity tables (items, categories, locations) with `asset`/`assetType` fields (icons, NOT photos). New `entity_images` table goes here.
- `itemize-graphql/src/graphql/schema.ts` — GraphQL type definitions, image fields need to be exposed here

### Frontend display
- `itemize-web/src/components/items/item-drawer.tsx` — Item detail drawer, Metadata card lives here or in the detail page
- `itemize-web/src/routes/_app/_layout/items/$id.tsx` — Item detail page route
- `itemize-web/src/data/types/item.ts` — Item type definitions, needs image data
- `itemize-web/src/types/base-entity.ts` — Shared entity types (EntityType, Asset)

### Existing patterns
- `itemize-graphql/src/repo/` — Repository pattern for data access (one file per entity)
- `itemize-graphql/src/loaders/` — DataLoader pattern for GraphQL batching
- `itemize-web/src/lib/query-keys.ts` — Query key factories for TanStack Query
- `itemize-web/src/lib/invalidation-registry.ts` — Centralized cache invalidation

### POC reference
- `scripts/image-poc/` — Validated pipeline spike. Sharp library used for image processing. Relevant for variant generation patterns.

### Design guidelines
- `itemize-web/DESIGN_GUIDELINES.md` — UI patterns and design system
- `docs/context/itemize_design_doc.md` — Product design document

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- **sharp** (validated in POC at `scripts/image-poc/`) — Image processing for variant generation (resize, format conversion)
- **AssetDisplay component** (`itemize-web/src/components/ui/asset-display.tsx`) — Renders icons/emojis/colors; new image display component can follow same pattern
- **Column factories** (`itemize-web/src/components/shared/column-factories.tsx`) — Creates table columns; could be extended for image columns in future phases

### Established Patterns
- **Repository pattern** — New image repo in `src/repo/entity-images.ts` following existing pattern
- **DataLoader batching** — Image loader in `src/loaders/` to efficiently batch image queries per entity
- **Drizzle ORM migrations** — `pnpm db:generate` + `pnpm db:migrate` for schema changes
- **Soft deletion** — All entities use `deleted`/`deleted_at`; entity_images should follow same pattern
- **Workspace scoping** — All queries filter by workspace_id; images inherit workspace from their parent entity

### Integration Points
- **GraphQL resolvers** — Item type needs `images` field resolved via DataLoader
- **Fastify route** — New `/api/images/:id` route for auth-gated image serving
- **Nginx gateway** — May need to proxy the image serving route

</code_context>

<deferred>
## Deferred Ideas

- Gallery/carousel view for multiple images on entity detail pages — future UI enhancement
- Image display in list/table views (thumbnails in name column) — likely Phase 4 or beyond
- Category and location image UI — after item images are proven
- S3/MinIO object storage — production deployment concern
- Presigned URLs — when S3 is introduced

</deferred>

---

*Phase: 01-image-storage-foundation*
*Context gathered: 2026-04-04*
