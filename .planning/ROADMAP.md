# Roadmap: Itemize

## Milestones

- ✅ **v1.0 Image Ingestion Pipeline** - Phases 01-04 (shipped 2026-04-06)
- 🚧 **v1.1 Graph Visualizer** - Phases 05-07 (in progress)

## Phases

<details>
<summary>✅ v1.0 Image Ingestion Pipeline (Phases 01-04) — SHIPPED 2026-04-06</summary>

See .planning/archive/ for v1.0 phase details.

- [x] **Phase 01: Entity Image Foundation** — Schema, storage, variants, serving
- [x] **Phase 02: Upload & Pipeline Infrastructure** — Ingest endpoint, upload UI, pipeline state
- [x] **Phase 03: AI Extraction & Segmentation** — LLM integration, bounding boxes, metadata extraction
- [x] **Phase 04: Review UI & Pipeline Polish** — Review page, accept/reject, stepper, undo

</details>

### 🚧 v1.1 Graph Visualizer

**Milestone Goal:** Add a force-directed graph visualization page showing connections between items, categories, locations, and tags — making hidden patterns in inventory data visible.

- [x] **Phase 05: Backend Graph API** — Dedicated GraphQL query serving graph nodes and edges with auth, workspace scoping, and soft-delete filtering (completed 2026-04-10)
- [x] **Phase 06: Graph Page & Core Visualization** — Force-directed graph page with color-coded, size-scaled nodes, labeled edges, zoom/pan, and sidebar navigation (completed 2026-04-12)
- [x] **Phase 07: Graph Interaction & Controls** — Hover highlight, click select, double-click navigate, node type toggles, and legend (completed 2026-04-22)

## Phase Details

### Phase 05: Backend Graph API
**Goal**: Backend serves complete graph data for a workspace in a single optimized query
**Depends on**: Phase 04 (existing entity data model and GraphQL infrastructure)
**Requirements**: GAPI-01, GAPI-02, GAPI-03, GAPI-04
**Success Criteria** (what must be TRUE):
  1. Authenticated user can query `graphData` and receive all nodes (items, categories, locations) and edges (category, location, parent-child, tag relationships) for their workspace in a single response
  2. Unauthenticated requests are rejected; users cannot access graph data from workspaces they don't belong to
  3. Soft-deleted entities are excluded from nodes, and edges referencing deleted entities are excluded from edges
  4. Each node includes a `connectionCount` reflecting its total number of relationships
**Plans**: 2 plans

Plans:
- [x] 05-01-PLAN.md — Graph data repository (TDD): tests + getGraphData implementation
- [x] 05-02-PLAN.md — GraphQL schema types + resolver with auth enforcement

### Phase 06: Graph Page & Core Visualization
**Goal**: User can view their inventory as a force-directed graph with organic clustering and visual differentiation
**Depends on**: Phase 05
**Requirements**: GVIZ-01, GVIZ-02, GVIZ-03, GVIZ-04, GVIZ-05, GVIZ-06, GVIZ-07, GVIZ-08, GINT-07
**Success Criteria** (what must be TRUE):
  1. User navigates to graph page from sidebar and sees a force-directed layout with items, categories, and locations as labeled, color-coded nodes that cluster organically
  2. Node sizes vary visibly by connection count — highly connected nodes are larger than sparsely connected ones
  3. Edges are visually differentiated by relationship type (category, location, parent-child, tag)
  4. User can zoom in/out and pan across the graph; canvas fills available viewport space and responds to window resize
  5. A loading indicator appears while graph data is being fetched
**Plans**: 2 plans

Plans:
- [x] 06-01-PLAN.md — Data layer & navigation wiring (types, fragment, hook, query keys, invalidation, sidebar)
- [x] 06-02-PLAN.md — Graph route & core visualization (ForceGraph2D, visual treatments, loading/empty states)

### Phase 07: Graph Interaction & Controls
**Goal**: User can explore and navigate their inventory data through interactive graph behaviors and filtering controls
**Depends on**: Phase 06
**Requirements**: GINT-01, GINT-02, GINT-03, GINT-04, GINT-05, GINT-06
**Success Criteria** (what must be TRUE):
  1. Hovering a node highlights its direct neighbors and connected edges while dimming unrelated nodes and edges
  2. Clicking a node selects it with persistent highlight; double-clicking a node navigates to that entity's detail page
  3. User can toggle category and location node visibility on/off, and the graph immediately updates to show/hide those node types and their edges
  4. A legend displays the color-to-entity-type mapping for items, categories, and locations
**Plans**: 2 plans

Plans:
- [x] 07-01-PLAN.md — Hover highlight, click-select, double-click navigation, and color legend
- [x] 07-02-PLAN.md — Toggle controls for category/location visibility with re-layout

## Progress

**Execution Order:**
Phases execute in numeric order: 05 → 06 → 07

| Phase | Milestone | Plans Complete | Status | Completed |
|-------|-----------|----------------|--------|-----------|
| 05. Backend Graph API | v1.1 | 2/2 | Complete    | 2026-04-10 |
| 06. Graph Page & Core Visualization | v1.1 | 2/2 | Complete    | 2026-04-12 |
| 07. Graph Interaction & Controls | v1.1 | 2/2 | Complete    | 2026-04-22 |
