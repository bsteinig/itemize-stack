# Itemize

## What This Is

Itemize is a personal inventory management app for tracking physical objects with metadata, categories, locations, and nested containment. Features include an AI-powered image ingestion pipeline (photo → LLM extraction → review → creation) and a graph visualizer for exploring connections across inventory data.

## Core Value

Know what you own, where it is, and how it connects — with minimal effort.

## Current Milestone: None — v1.1 shipped

**v1.1 Graph Visualizer shipped 2026-04-22.** Planning next milestone.

## Requirements

### Validated

<!-- Capabilities validated during v1.0 milestone -->

- ✓ Item CRUD with metadata, soft deletion, and workspace scoping — existing
- ✓ Category system with custom metadata schemas — existing
- ✓ Location management for physical storage context — existing
- ✓ Item nesting up to 5 levels (parent-child hierarchy) — existing
- ✓ Authentication with Better Auth and session management — existing
- ✓ Multi-workspace support with role-based access — existing
- ✓ GraphQL API with DataLoader optimization — existing
- ✓ Search across items, categories, and locations — existing
- ✓ Entity image support in data model (items, categories, locations) — v1.0 Phase 1
- ✓ Image storage: cropped thumbnails/segments persisted and associated with created items — v1.0 Phase 1
- ✓ Image upload (camera capture and file upload) from frontend — v1.0 Phase 2
- ✓ Backend image processing pipeline (receive, store, segment, extract) — v1.0 Phase 2
- ✓ Image segmentation to identify individual items in group photos — v1.0 Phase 3
- ✓ LLM-based structured extraction: name, category, description, metadata fields — v1.0 Phase 3
- ✓ Category-schema-aware extraction (LLM receives existing category schemas as context) — v1.0 Phase 3
- ✓ Location inference from photo context, matching existing locations or suggesting new ones — v1.0 Phase 3
- ✓ One-level parent-child relationship inference (container + contents) — v1.0 Phase 3
- ✓ New category suggestion when items don't match existing categories — v1.0 Phase 3
- ✓ Review/confirmation UI showing proposed items before creation — v1.0 Phase 4
- ✓ User can edit, accept, or reject individual proposed items — v1.0 Phase 4

<!-- Capabilities validated during v1.1 milestone -->

- ✓ Graph visualization page accessible from sidebar navigation — v1.1 Phase 06
- ✓ Force-directed layout with organic clustering — v1.1 Phase 06
- ✓ Items, Categories, Locations as distinct node types — v1.1 Phase 05/06
- ✓ Toggle visibility of Category and Location nodes — v1.1 Phase 07
- ✓ Edges for Item→Category, Item→Location, Parent→Child relationships — v1.1 Phase 05
- ✓ Node size scales with connection count — v1.1 Phase 06
- ✓ Color-coded nodes by entity type — v1.1 Phase 06
- ✓ Click to highlight node and connected edges/neighbors — v1.1 Phase 07
- ✓ Double-click to navigate to entity detail page — v1.1 Phase 07
- ✓ Color legend with entity type indicators — v1.1 Phase 07

### Active

<!-- No active requirements — between milestones -->

### Out of Scope

- Batch/multi-image ingestion in one session — single image per ingestion for v1
- Deep nesting inference (2+ levels) — one level of container-contents only
- Client-side ML/segmentation — backend handles entire pipeline
- Real-time camera stream analysis — capture then upload
- Video ingestion — photos only
- Image editing/annotation in the review UI
- Duplicate detection against existing inventory

## Context

**Existing stack:** Fastify + Mercurius GraphQL backend, React + TanStack Router frontend, PostgreSQL with Drizzle ORM, nginx gateway. All entities belong to a workspace (multi-tenant). Soft deletion pattern throughout.

**v1.0 shipped:** Full image ingestion pipeline — photo upload → LLM extraction (Gemini 2.5 Flash) → review UI with accept/reject → inventory creation. Entity images with Sharp-based WebP variant generation, local filesystem storage, auth-gated serving. Pipeline stepper UI, source photo overlay with SVG bounding boxes, editable proposed item cards, category/location combobox, confidence badges, delayed commit with undo toasts.

**v1.1 shipped:** Graph Visualizer — force-directed graph page with ForceGraph2D (Canvas-based), dark theme, color-coded nodes by entity type, hover highlight with neighborhood dimming, click-to-select with persistent ring, double-click navigation to entity detail, toggle controls for category/location visibility, color legend. Backend graphData query with auth, soft-delete filtering, connectionCount.

**Tech additions in v1.1:** react-force-graph-2d v1.29.1 (Canvas-based force-directed graph), d3-force physics simulation.

## Constraints

- **Architecture**: Backend-only processing — frontend uploads image, backend handles segmentation + LLM calls + item creation
- **LLM Provider**: Gemini 2.5 Flash primary (validated in POC), GPT-4o fallback via provider-agnostic Vercel AI SDK
- **Nesting**: One level only for inferred parent-child relationships
- **Images**: Single image per ingestion session
- **Storage**: Need to introduce image storage — thumbnails/crops of segmented items persisted with entities

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Structured output over tool calling | Simpler, more predictable, keeps backend in control of domain logic | ✅ Validated — POC confirmed `generateText` + `Output.object()` works reliably |
| Backend-only pipeline | Keep client simple, centralize expensive operations, easier to optimize | ✅ Validated — v1.0 shipped with all processing server-side |
| One-level nesting inference | Reduces complexity while still capturing obvious container relationships | ✅ Validated — container/contents detection works well |
| Single image per session | Simpler UX and pipeline for v1, batch can come later | ✅ Validated — clean UX flow, no confusion |
| Review before creation | Users confirm/edit proposed items — never auto-create without approval | ✅ Validated — card-based triage with accept/reject + undo |
| LLM suggests new categories/locations | More useful extraction, user confirms during review step | ✅ Validated — POC showed LLM correctly suggests "Home Decor", "Fasteners", "Personal Care" etc. |
| Gemini 2.5 Flash as primary LLM | Best cost/quality ratio for vision tasks, native bounding boxes, ~$0.002/image | ✅ Validated — POC confirmed quality, latency (10-28s), negligible cost |
| Two-pass extraction (identify → metadata) | Avoids context explosion; send full category schemas only for matched categories | ✅ Validated — POC showed reliable metadata extraction with focused context |
| Array-based Zod schemas for metadata | Gemini returns empty `{}` for `z.record()` with complex value types | ✅ Validated — `z.array({key, value, confidence})` works, `z.record()` does not |
| Explicit item-filtering in prompts | LLM identifies furniture/fixtures as items without guidance | ✅ Validated — prompt must say "portable objects only, NOT furniture/shelving" |
| 10% padding on bounding box crops | Raw LLM bounding boxes clip item edges | ✅ Validated — padding produces better thumbnails |
| Delayed commit with undo | Prevent accidental accepts, let user course-correct | ✅ Validated — 5s toast with Undo works well |
| Directory-based image storage | Variants as sibling files in a directory (not suffix pattern) | ✅ Validated — cleaner than `key-variant.webp`, works for both entity and pipeline images |
| react-force-graph-2d for visualization | Canvas-based, handles 500+ nodes, d3-force physics, declarative React API | ✅ Validated — smooth rendering, ~105KB gzipped, good DX |
| Single graphData query (no pagination) | Graph needs all data at once for force simulation; v1 inventories are small | ✅ Validated — 3 parallel Drizzle queries via Promise.all, fast enough |
| Canvas over SVG for graph rendering | SVG breaks at 500+ nodes; Canvas maintains 60fps | ✅ Validated — custom nodeCanvasObject/linkCanvasObject work well |
| GraphQL enum parent_child (underscore) | Hyphens invalid in GraphQL enum values; matches existing like_new convention | ✅ Validated — caught hyphen bug during integration audit |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd-transition`):
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone** (via `/gsd-complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-04-22 after v1.1 milestone complete — Graph Visualizer shipped*
