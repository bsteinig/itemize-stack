# Phase 3: LLM Extraction & Spatial Inference - Context

**Gathered:** 2026-04-05
**Status:** Ready for planning

<domain>
## Phase Boundary

The system intelligently extracts structured inventory data from uploaded photos — identifying multiple items, categorizing them against workspace context, populating metadata, and inferring spatial relationships. This phase builds the LLM extraction service that integrates into the existing ingest pipeline. It does NOT include the Review UI (Phase 4) — it produces proposed items that Phase 4 consumes.

Requirements: EXTR-01, EXTR-02, EXTR-03, EXTR-04, EXTR-05, EXTR-06, EXTR-07, SPAT-01, SPAT-02, SPAT-03

</domain>

<decisions>
## Implementation Decisions

### Extraction results storage
- **D-01:** **Dedicated `proposed_items` table** — each proposed item is a row with structured columns (name, description, category ref, location ref, parent ref, overall confidence, bounding_box JSONB, status, crop_image_key)
- **D-02:** **Metadata stored as JSONB** on the proposed_item row — array of `{key, value, confidence}` objects matching the POC schema pattern
- **D-03:** **Status lifecycle: pending → accepted/rejected** — Phase 4 updates status in-place, then creates real items from accepted rows
- **D-04:** **User edits stored on the proposed_item row** — changes persist across sessions so the user doesn't lose work; the row tracks both LLM original and user overrides

### Workspace context strategy
- **D-05:** **Send all categories and all locations** — personal inventory workspaces have <50 categories typically, fits easily in LLM context window
- **D-06:** **Pass 1 gets category names + IDs only** — keeps identification pass focused and token-efficient
- **D-07:** **Pass 2 gets full metadata schemas for matched categories only** — same pattern validated in POC, avoids context explosion
- **D-08:** **Locations (name + description) in both passes** — lightweight text, minimal token cost, helps both identification and spatial inference
- **D-09:** **Skip non-visual metadata types** — don't send `date`, `json`, `user` fields to the LLM; only send `string`, `number`, `boolean`, `select`, `multi-select` (fields the LLM can actually extract from a photo)

### Bounding box crops & image association
- **D-10:** **Crop immediately after Pass 1** — bounding box crops generated before Pass 2 starts; crops can be stored in parallel with Pass 2 execution
- **D-11:** **Crops stored under pipeline run path** — e.g., `{workspace}/ingest/{pipelineId}/crops/{itemIndex}.webp`, linked to proposed_items via `crop_image_key` column
- **D-12:** **Two variants per crop** — thumbnail (200px) + display (800px), same as Phase 1 entity images
- **D-13:** **Bounding box coordinates preserved** on proposed_item alongside crop key — enables Review UI overlay visualization (REVW-05)
- **D-14:** 10% padding on bounding boxes before cropping (validated in POC)

### LLM failure handling
- **D-15:** **`completed_empty` pipeline status** for zero items found — distinct from `completed` and `failed`, so Review UI shows "No items found in this photo. Try a different angle or photo."
- **D-16:** **One retry with simplified prompt** on LLM API errors (timeout, rate limit, malformed response), then fail gracefully with "Try Again" button — aligns with Phase 2's D-15 manual retry pattern
- **D-17:** **No confidence threshold** — include all items the LLM returns; confidence displayed visually in Review UI so the user decides what to keep
- **D-18:** **Token usage + cost + latency stored on pipeline_runs** — three new columns for debugging and future optimization

### Agent's Discretion
- Exact pipeline stage names for LLM extraction steps (extending Phase 2's validate → store → variants stages)
- Prompt template structure (building on POC patterns in `scripts/image-poc/src/llm.ts`)
- How workspace categories/locations are queried and formatted for LLM context
- `proposed_items` table column types, indexes, and migration strategy
- Error message copy for LLM-specific failures
- Whether to use a service class or functional module for the extraction service
- How to handle the "suggested new category" and "suggested new location" entity references in the proposed_items schema
- Retry prompt simplification strategy (what to remove from the prompt on retry)

</decisions>

<specifics>
## Specific Ideas

- The extraction service should mirror the POC's two-pass architecture (`scripts/image-poc/src/llm.ts`) but replace fixture data with real workspace queries
- Proposed items should feel like a "staging area" — they're not real inventory yet, just proposals waiting for user approval
- The `proposed_items` table should be designed so Phase 4 can query them efficiently: all proposed items for a pipeline run, with status filtering
- When the LLM suggests a new category or location, store the suggested name as text (not a foreign key) — Phase 4 will handle creation if the user accepts
- Pipeline stage progression should be visible in the existing pipeline_runs tracking (extending `currentStage` values)

</specifics>

<canonical_refs>
## Canonical References

### POC (validated extraction patterns)
- `scripts/image-poc/src/llm.ts` — Two-pass extraction with system prompts, Vercel AI SDK, `generateText` + `Output.object()`. Production service mirrors this architecture.
- `scripts/image-poc/src/schemas.ts` — Zod schemas for LLM structured output. Array-based metadata fields (`z.array({key, value, confidence})`), entity references (`existingId | suggested`), bounding boxes.
- `scripts/image-poc/src/types.ts` — TypeScript types for extraction results, bounding boxes, identified items, extracted metadata.
- `scripts/image-poc/src/crop.ts` — Sharp bounding box cropping with padding. Reusable for production cropping.

### Pipeline infrastructure (Phase 2)
- `itemize-graphql/src/services/pipeline/ingest-pipeline.ts` — Current pipeline: validate → store_original → generate_variants → completed. Phase 3 extends this with LLM stages.
- `itemize-graphql/src/repo/pipeline-runs.ts` — CRUD for pipeline_runs table. Needs `updatePipelineRun` extended for new columns.
- `itemize-graphql/src/routes/ingest.ts` — POST /api/ingest route. Pipeline runs synchronously (10-28s acceptable per D-10 from Phase 2).
- `itemize-graphql/src/services/pipeline/types.ts` — PipelineError, PipelineStatus types.

### Workspace data (LLM context sources)
- `itemize-graphql/src/db/schema.ts` — `categories`, `metadataDefinitions`, `selectOptions`, `locations` tables — source data for LLM context building
- `itemize-graphql/src/repo/` — Repository functions for querying categories, locations, metadata definitions

### Image infrastructure (Phase 1)
- `itemize-graphql/src/services/image-storage/` — StorageProvider interface + LocalStorageProvider for storing crops
- `itemize-graphql/src/services/image-processing.ts` — Sharp variant generation (reuse for crop variants)
- `itemize-graphql/src/db/schema.ts` — `entityImages` table (reference for how images associate with entities)

### Dependencies (validated in POC)
- `ai@6.0.146` — Vercel AI SDK for `generateText` + `Output.object()`
- `@ai-sdk/google@3.0.58` — Gemini provider
- `sharp@0.34.5` — Image processing (already a backend dependency from Phase 1)
- `zod@3.25.76` — Schema definitions for structured output

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- **POC extraction logic** (`scripts/image-poc/src/llm.ts`) — System prompts, two-pass flow, provider setup. Production service adapts this with real workspace data instead of fixtures.
- **POC Zod schemas** (`scripts/image-poc/src/schemas.ts`) — Validated schemas for LLM structured output. Can be adapted for production use.
- **POC crop function** (`scripts/image-poc/src/crop.ts`) — Sharp-based bounding box cropping with padding. Directly reusable.
- **StorageProvider** (`src/services/image-storage/`) — Store crops using the same storage abstraction as entity images.
- **processImageVariants** (`src/services/image-processing.ts`) — Generate thumbnail + display variants for crops.
- **Pipeline run tracking** (`src/repo/pipeline-runs.ts`) — Extend for LLM stages and new columns.

### Established Patterns
- **Repository pattern** — New `proposed-items.ts` in `src/repo/` following existing conventions
- **Drizzle ORM** — New `proposed_items` table migration, references to `pipeline_runs`
- **Service modules** — Extraction service in `src/services/` following pipeline service pattern
- **Workspace scoping** — Proposed items inherit workspace from pipeline_run
- **Soft deletion** — proposed_items won't need soft delete (lifecycle is status-based: pending → accepted/rejected)

### Integration Points
- **Ingest pipeline** — Extend `runIngestPipeline()` to add extraction stages after variant generation
- **Category repo** — Query all categories + metadata definitions for workspace context building
- **Location repo** — Query all locations for workspace context building
- **Storage provider** — Store crop images under pipeline run path
- **Pipeline runs schema** — Add `llmTokensUsed`, `llmCostEstimate`, `llmLatencyMs` columns

</code_context>

<deferred>
## Deferred Ideas

- Multi-image batch extraction (BTCH-01, BTCH-02) — v2 requirement
- GPT-4o fallback implementation — provider-agnostic via Vercel AI SDK, but only Gemini for v1
- Duplicate detection against existing inventory (QUAL-01) — v2 requirement
- Image quality pre-check before LLM call (QUAL-03) — v2 requirement
- WebSocket/SSE for real-time extraction progress — synchronous is fine for v1
- Extraction history/re-processing (WKFL-03) — v2 requirement
- Confidence-based auto-accept (skip review for high-confidence items) — future UX optimization

</deferred>

---

*Phase: 03-llm-extraction-spatial-inference*
*Context gathered: 2026-04-05*
