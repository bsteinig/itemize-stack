---
gsd_state_version: 1.0
milestone: v1.1
milestone_name: Graph Visualizer
status: unknown
stopped_at: Completed 07-02-PLAN.md
last_updated: "2026-04-22T21:53:56.839Z"
progress:
  total_phases: 3
  completed_phases: 3
  total_plans: 6
  completed_plans: 6
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-04-06)

**Core value:** Know what you own, where it is, and how it connects — with minimal effort.
**Current focus:** Phase 07 — graph-interaction-controls

## Current Position

Phase: 07 (graph-interaction-controls) — EXECUTING
Plan: 2 of 2

## Performance Metrics

**Velocity:**

- Total plans completed: 0
- Average duration: —
- Total execution time: 0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| - | - | - | - |

**Recent Trend:**

- Last 5 plans: —
- Trend: —

*Updated after each plan completion*
| Phase 01 P00 | 1min | 1 tasks | 3 files |
| Phase 01 P01 | 23min | 2 tasks | 11 files |
| Phase 01 P02 | 9min | 3 tasks | 15 files |
| Phase 02 P00 | 1min | 1 tasks | 3 files |
| Phase 02 P01 | 15min | 2 tasks | 10 files |
| Phase 02 P02 | 4min | 3 tasks | 7 files |
| Phase 03 P00 | 8min | 2 tasks | 9 files |
| Phase 03 P01 | 42min | 2 tasks | 9 files |
| Phase 03 P02 | 34min | 2 tasks | 5 files |
| Phase 04 P02 | 4min | 2 tasks | 2 files |
| Phase 04 P00 | 7min | 2 tasks | 5 files |
| Phase 04 P01 | 8min | 2 tasks | 9 files |
| Phase 04 P03 | 4min | 3 tasks | 9 files |
| Phase 05 P01 | 4min | 2 tasks | 2 files |
| Phase 05 P02 | 3min | 2 tasks | 2 files |
| Phase 06 P01 | 4min | 2 tasks | 9 files |
| Phase 06 P02 | 3min | 2 tasks | 2 files |
| Phase 07 P01 | 3min | 2 tasks | 2 files |
| Phase 07 P02 | 2min | 2 tasks | 2 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent decisions affecting current work:

- [Roadmap]: 4-phase structure derived from requirement clusters (IMGS → UPLD/PIPE → EXTR/SPAT → REVW/PIPE-01)
- [Roadmap]: SPAT requirements grouped with EXTR (same LLM service, same calls) rather than separate phase
- [Roadmap]: PIPE-01 (progress indicator) placed in Phase 4 (frontend UX concern, not pipeline architecture)
- [Phase 01]: Used it.todo() markers across 3 test files to establish 23-behavior test contract before implementation
- [Phase 01]: Fixed pre-existing test helper: PG migrations to SQLite conversion with now() function, boolean wrapping, and ALTER TABLE stripping
- [Phase 01]: StorageProvider interface established for future S3 swap — LocalStorageProvider implemented for v1
- [Phase 01]: Image variants: original + thumbnail(200px) + display(800px) all in WebP format via Sharp
- [Phase 01]: Image URLs computed in resolvers (/api/images/:id/:variant), not stored in DB — keeps URLs flexible
- [Phase 01]: Auth-gated image serving: session cookie + workspace membership check before file streaming
- [Phase 01]: Cache-Control: private, max-age=31536000, immutable for image responses — images immutable once stored
- [Phase 02]: 27 it.todo() test stubs established as test contract before Phase 2 implementation
- [Phase 02]: Sharp metadata for format validation over MIME type — more reliable, catches disguised files
- [Phase 02]: Raw original stored before variants (PIPE-03 recovery) — if variant generation fails, original survives
- [Phase 02]: Better Auth sign-up API for integration test auth — manual session insertion doesn't work with Better Auth's session lookup
- [Phase 02]: XHR over fetch for upload progress — fetch API does not support upload.onprogress
- [Phase 02]: HEIC extension fallback validation — iOS reports empty file.type for HEIC files
- [Phase 02]: Page-level state machine for /ingest — explicit states for multi-step upload flow
- [Phase 03]: ALTER TABLE ADD COLUMN preserved in pgToSqlite test helper (SQLite supports ADD COLUMN but not other ALTERs)
- [Phase 03]: GOOGLE_API_KEY as optional env var — server starts without it, LLM calls fail gracefully
- [Phase 03]: JSONB columns (bounding_box, extracted_metadata, user_edits) for flexible LLM output storage
- [Phase 03]: Zod schemas use z.array(metadataFieldSchema) not z.record() per POC validation
- [Phase 03]: Context builder VISUAL_TYPES set: string/number/boolean/select/multi-select (D-09)
- [Phase 03]: Crop service applies 10% padding (D-14) with clamping; stores thumbnail+display variants
- [Phase 03]: AI SDK v6 ImagePart uses mediaType property (not mimeType) — adapted from plan
- [Phase 03]: Pipeline tests mock LLM service at module level for fast deterministic testing
- [Phase 04]: Route type assertion for /ingest/$pipelineRunId — route not yet created, navigate uses 'as any' until route file exists
- [Phase 04]: currentStage is approximate during processing — actual stage-by-stage progress would require WebSocket/SSE (out of scope for v1)
- [Phase 04]: Used StorageProvider.retrieve() instead of plan's .read() — adapted to actual interface
- [Phase 04]: Added scalar JSON + GraphQLScalarType resolver for extractedMetadata/userEdits JSON fields
- [Phase 04]: Service-layer pattern for review: review-service.ts encapsulates multi-step accept transaction chain keeping resolvers thin and testable
- [Phase 04]: Containers-first ordering in batch accept: isContainer=true sorted before children for parent ID mapping
- [Phase 04]: CategoryLocationCombobox as dedicated component rather than modifying SearchableEntitySelect
- [Phase 04]: Delayed commit pattern: 5s setTimeout between optimistic state and mutation, undo cancels timer
- [Phase 04]: shouldFilter=false on cmdk Command to preserve 'Create:' items during manual search filtering
- [Phase 05]: 3 parallel Drizzle queries for graph data: Set-based ghost edge exclusion + Map-based bidirectional connectionCount
- [Phase 05]: parent_child underscore in GraphQL enum — hyphens not allowed, follows existing like_new convention
- [Phase 05]: Reuse workspaceIdParamSchema — no new Zod schema needed for graph resolver
- [Phase 06]: 5-minute staleTime on useGraphData — graph data changes infrequently
- [Phase 06]: Broad graphKeys.all() invalidation on all entity mutations for graph freshness
- [Phase 06]: Canvas rendering over DOM for ForceGraph2D — performance with large node counts
- [Phase 06]: sqrt-based node sizing: Math.sqrt(connectionCount + 1) * 4 radius for visual scaling
- [Phase 06]: cooldownTicks=200 for natural simulation stabilization before zoomToFit
- [Phase 07]: Set-based highlight state (hoveredNode, highlightNodes, highlightLinks) for graph neighborhood tracking
- [Phase 07]: 300ms timestamp-ref double-click detection for entity navigation (avoids native dblclick timing)
- [Phase 07]: Custom toggle switch over shadcn Switch for dark canvas aesthetic; filteredGraphData separate memo from graphData

### Pending Todos

None yet.

### Blockers/Concerns

- ~~[Research]: LLM-native segmentation (bounding boxes vs SAM/YOLO) needs validation spike early in Phase 3~~ → **RESOLVED by POC**: Gemini 2.5 Flash returns usable bounding boxes natively. No SAM/YOLO needed. Bounding boxes need ~10% padding for good crops.
- ~~[Research]: Prompt optimization will require 2-3 iteration cycles in Phase 3~~ → **PARTIALLY RESOLVED by POC**: Key prompt patterns validated (item filtering, two-pass, array metadata). Production prompts will still need tuning with real workspace data.
- ~~[Research]: Gemini 2.5 Flash pricing is low-confidence — log token usage from first integration~~ → **RESOLVED by POC**: ~4K-7.6K tokens/image, ~$0.002/image on paid tier. Free tier: 250 req/day, 10 req/min. Negligible cost.
- [New]: Gemini structured output does NOT support `z.record()` with complex value schemas — must use `z.array()` of `{key, value, confidence}` objects. Critical for Phase 3 schema design.
- [New]: Prompts must explicitly exclude furniture/fixtures or LLM identifies drawers, shelves, cabinets as inventory items. Must bake this into production prompt templates.

### POC Artifacts

- **Location:** `scripts/image-poc/` (standalone CLI, not coupled to app)
- **Test results:** `scripts/image-poc/output/` (gitignored)
- **Validated stack:** `ai@6.0.146`, `@ai-sdk/google@3.0.58`, `sharp@0.34.5`, `zod@3.25.76`
- **Model:** `gemini-2.5-flash` (not preview builds — `gemini-2.5-flash-preview-*` models are deprecated)
- **Prompt patterns:** See `scripts/image-poc/src/llm.ts` for validated system prompts and two-pass architecture

## Session Continuity

Last session: 2026-04-22T21:53:56.836Z
Stopped at: Completed 07-02-PLAN.md
Resume file: None
