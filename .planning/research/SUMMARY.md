# Project Research Summary

**Project:** Itemize v1.1 — Graph Visualizer
**Domain:** Force-directed graph visualization for personal inventory management
**Researched:** 2026-04-06
**Confidence:** HIGH

## Executive Summary

The graph visualizer adds an Obsidian-style force-directed graph page to the Itemize inventory app, letting users visually explore relationships between items, categories, locations, and tags. This is a well-understood problem space — force-directed graph visualization has been refined across Obsidian, TheBrain, Logseq, Neo4j Bloom, and dozens of d3-based tools over 10+ years. The recommended approach is to add **one new frontend dependency** (`react-force-graph-2d`), **one new GraphQL query** (`graphData`), and **one new repo function** — no new database tables, no new backend services, no new infrastructure. The entire feature is a read-only view layer over existing data.

The technical approach is clear and low-risk: compute the graph shape (nodes + edges) server-side in a single optimized SQL query, then render client-side with `react-force-graph-2d` using HTML5 Canvas. Canvas was chosen over SVG (which breaks down at 500+ nodes) and WebGL (overkill for <10K nodes). The library handles force physics, pan/zoom, drag, hit testing, and click events out of the box — every v1.1 requirement maps to a built-in prop or callback. Bundle impact is ~105KB gzipped, lighter than the existing recharts dependency.

The primary risks are all well-documented and preventable: (1) putting simulation state in React state instead of refs (causes 60fps re-render thrashing), (2) reusing existing entity queries instead of a dedicated graph query (causes 10x over-fetching), and (3) forgetting cleanup on component unmount (causes memory leaks on navigation). All three are Phase 1 architectural decisions — get them right at the start and the rest flows smoothly. The feature is small enough (8 new files, 3 modified files) to ship in a focused sprint.

## Key Findings

### Recommended Stack

One new dependency. Everything else is already installed.

**Core technologies:**
- **`react-force-graph-2d` ^1.29.1:** Force-directed graph React component — Canvas rendering, d3-force physics, declarative props for every v1.1 requirement. 251K npm downloads/week, active maintenance, peer dep `react: "*"` works with React 19. Minutes to integrate.
- **Existing stack (no changes):** TanStack Query (fetch + cache graph data), TanStack Router (navigate on double-click), Tailwind + shadcn/ui (layout, toggles, legend), Drizzle ORM (graph data query)

**What NOT to add:** Three.js/WebGL (overkill), graphology (data lives in PostgreSQL), Zustand/Jotai (UI state is local), full d3 (library exposes d3-force via ref), Web Workers (not needed under 10K nodes).

### Expected Features

**Must have (table stakes — P1):**
- Force-directed layout with organic clustering
- Color-coded nodes by entity type (item/category/location/tag)
- Node size scales with connection count
- Hover → highlight neighborhood (dim non-neighbors)
- Click to select + persistent highlight; double-click → navigate to entity detail
- Toggle category/location/tag node visibility
- Edge type differentiation (color/dash per relationship type)
- Node labels, legend/color key, zoom & pan, responsive canvas, loading state

**Should have (post-validation — P2):**
- Search → highlight and center on node
- Entity thumbnails in item nodes (leverages existing image system)
- Drag nodes to reposition
- Fit-to-screen button

**Defer (v1.2+):**
- Sidebar detail panel on select
- Local graph mode (N-hop neighborhood)
- Tag nodes as toggleable type (vs. just edges)
- Configurable force parameters UI
- 3D visualization, graph editing, real-time updates, analytics, minimap, export

### Architecture Approach

The graph integrates as a read-only view layer: one new repo function assembles nodes/edges from 4 existing tables via optimized SQL, one new resolver enforces auth, one new TanStack Query hook caches the result. The frontend is three components: `GraphPage` (container + state), `GraphCanvas` (ForceGraph2D wrapper), `GraphToolbar` (toggles). Filtering happens client-side on the full cached dataset — toggles are instant, no refetching. Lazy loading via TanStack Router + Vite chunking ensures zero impact on initial bundle.

**Major components:**
1. **`repo/graph.ts`** — Single `findGraphData(workspaceId)` function; queries items, categories, locations, tags + tag_instances; assembles `{ nodes, edges }` with precomputed `connectionCount`
2. **GraphQL schema + resolver** — `GraphData`, `GraphNode`, `GraphEdge` types; `graphData(workspaceId)` query with auth/workspace membership checks
3. **`useGraphData` hook** — TanStack Query with `graphKeys.data(workspaceId)`, 5-minute `staleTime`, invalidated by entity mutations via existing `invalidationRegistry`
4. **`GraphPage` → `GraphCanvas` + `GraphToolbar`** — Container holds toggle/highlight state, filters data, passes to Canvas wrapper; toolbar uses existing shadcn Toggle components

### Critical Pitfalls

1. **React re-render thrashing** — Force simulation updates 60x/sec; putting positions in React state freezes the UI. **Avoid:** Use `react-force-graph-2d` which keeps simulation state in refs and renders to Canvas. Never `setState` with position data.

2. **Over-fetching graph data** — Reusing existing entity queries transfers 10x more data and requires 3+ round trips. **Avoid:** Build a dedicated `graphData` GraphQL query returning only `id`, `label`, `type`, `connectionCount`, and edge references (~50 bytes/node vs ~500 bytes with full entity fields).

3. **Memory leaks on navigation** — Force simulation runs via `requestAnimationFrame` and doesn't stop when the component unmounts. **Avoid:** Call `simulation.stop()` in `useEffect` cleanup. Test by navigating to/from graph 10x and checking memory.

4. **Soft-deleted ghost nodes** — Graph query must filter `deleted = false` AND validate edges against the filtered node set (items may reference deleted categories). **Avoid:** Bake soft-delete filtering into the repo function from day one; add test case for deleted entity exclusion.

5. **Stale graph after CRUD** — New `graphKeys` won't be in the existing invalidation registry. **Avoid:** Add `graphKeys.all()` invalidation to all entity mutation types when creating the hook.

## Implications for Roadmap

Based on research, suggested phase structure:

### Phase 1: Backend Graph API
**Rationale:** The entire frontend depends on having the right data shape. The dedicated `graphData` query is the foundation — get it right first and frontend development can proceed against a real API.
**Delivers:** `graphData(workspaceId)` GraphQL query returning `{ nodes, edges }` with auth, workspace scoping, soft-delete filtering, and precomputed connection counts.
**Addresses:** Graph Data Query (foundation for all features)
**Avoids:** Over-fetching (Pitfall 2), ghost nodes from soft-delete (Pitfall 7), workspace authorization bypass (Security)
**Scope:** 3 files: `repo/graph.ts`, schema additions, resolver addition. Follows existing patterns exactly.

### Phase 2: Frontend Data Layer + Core Visualization
**Rationale:** With the API in place, build the data hook and core graph component together — they're tightly coupled and the graph component needs real data to tune force parameters. This is the largest phase but the pieces are well-defined. Installing `react-force-graph-2d` and wiring it up is straightforward because every requirement maps to a built-in prop.
**Delivers:** Working graph page with force-directed layout, color-coded nodes, size scaling, hover highlight, click select, double-click navigate, labels, zoom/pan, toggle controls, edge type differentiation, legend, loading/empty states.
**Addresses:** All P1 features from FEATURES.md
**Avoids:** Re-render thrashing (Pitfall 1 — Canvas rendering via library), memory leaks (Pitfall 3 — cleanup on unmount), SVG scaling (Pitfall 4 — Canvas from day one), layout instability (Pitfall 5 — warmupTicks), stale data (Pitfall 8 — invalidation wiring)
**Scope:** 8 new frontend files, 3 modified files, 1 npm install, Vite chunk config.

### Phase 3: Integration & Polish
**Rationale:** Route wiring, sidebar navigation, and interaction polish are the final layer. This phase is small and mechanical — mostly connecting things that already work.
**Delivers:** Graph accessible from sidebar navigation, lazy-loaded route, double-click navigation working end-to-end, click/drag disambiguation verified on touch, responsive canvas sizing, DPI-aware rendering.
**Addresses:** Route integration, navigation entry, responsive behavior
**Avoids:** Click/drag ambiguity (Pitfall 6 — test on touch devices)
**Scope:** Route file, sidebar constant update, touch testing.

### Phase 4: Post-Validation Enhancements (P2 Features)
**Rationale:** Ship the core graph, validate that users engage with it, then add discoverability features. Search, thumbnails, and drag are polish — they make a good graph great but aren't needed to prove the concept.
**Delivers:** Search → highlight, entity thumbnails in nodes, drag to reposition, fit-to-screen button.
**Addresses:** P2 features from FEATURES.md
**Scope:** Incremental additions to existing components.

### Phase Ordering Rationale

- **Backend before frontend** because the graph query shape drives all frontend types, hooks, and component props. Developing against mock data creates a translation layer that must be deleted later.
- **Data layer + visualization together** because force tuning (charge strength, link distance, cooldown) can only be done with real data. Splitting these into separate phases means re-tuning later.
- **Integration last** because route wiring and sidebar changes are trivial and depend on everything else being functional.
- **P2 features deferred** because the core graph delivers 90% of the value. Search and thumbnails are additive, not foundational.

### Research Flags

Phases likely needing deeper research during planning:
- **Phase 2 (Core Visualization):** Force tuning parameters need experimentation with real inventory data. The STACK.md provides starting values (`charge: -120`, `link distance: 80`, `cooldownTicks: 200`) but these must be adjusted during implementation. No external research needed — just iterative tuning.

Phases with standard patterns (skip research-phase):
- **Phase 1 (Backend API):** Follows the exact pattern of existing repo functions and resolvers. No unknowns.
- **Phase 3 (Integration):** Follows existing route/sidebar patterns verbatim. No unknowns.
- **Phase 4 (P2 Features):** All features are well-documented in the react-force-graph-2d API. No unknowns.

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | HIGH | `react-force-graph-2d` verified on npm registry — version, peer deps, downloads, API surface all confirmed. Only one new dependency. |
| Features | HIGH | Patterns well-established across Obsidian, TheBrain, Logseq, Neo4j Bloom. Inventory-specific adaptations (typed nodes, typed edges, entity toggles) are straightforward. |
| Architecture | HIGH | Based on direct codebase analysis of existing repo/resolver/hook/route patterns. The graph feature follows every existing convention. |
| Pitfalls | HIGH | Force graph pitfalls are extremely well-documented. All critical pitfalls (re-render thrashing, over-fetching, memory leaks) have clear prevention strategies that align with the chosen architecture. |

**Overall confidence:** HIGH

### Gaps to Address

- **Force tuning parameters** are starting estimates, not validated. Charge strength, link distance, and cooldown ticks need tuning with real inventory data during Phase 2. Low risk — adjustment is trivial via props.
- **Bundle size estimates** (~105KB gzipped) are based on unpacked sizes and typical gzip ratios, not measured. Verify after `pnpm add` with actual Vite build output.
- **Performance at 3,000+ nodes** is projected from d3-force documentation and community benchmarks, not tested with Itemize data specifically. Low risk — personal inventory rarely exceeds a few hundred items.
- **Touch device interaction** (click/drag/pinch) needs manual testing. `react-force-graph-2d` handles pointer events but mobile behavior should be verified during Phase 3.

## Sources

### Primary (HIGH confidence)
- npm registry: `react-force-graph-2d` v1.29.1 — version, peer deps (`react: "*"`), downloads (251K/week), last release (Feb 2026)
- npm registry: `@react-sigma/core`, `sigma`, `graphology`, `reagraph`, `react-cytoscapejs` — for alternatives comparison
- GitHub: `vasturiano/react-force-graph` — full API documentation (nodeVal, nodeColor, nodeVisibility, nodeCanvasObject, onNodeClick, d3Force, zoom, zoomToFit)
- Itemize codebase: `repo/items.ts`, `graphql/schema.ts`, `resolvers.ts`, `hooks/items/`, `data/fragments/`, `lib/query-keys.ts`, `constants/sidebar.ts`, `routes/_app/_layout/` — existing patterns verified by direct inspection
- Obsidian Graph View — interaction patterns, force behavior, filtering UX
- TheBrain — typed relationships, focused navigation model

### Secondary (MEDIUM confidence)
- Bundle size estimates (~105KB gzipped) — calculated from npm `dist.unpackedSize` + typical gzip ratios
- Performance characteristics (FPS by node count) — d3-force documentation + community benchmarks
- `react-force-graph-2d` internal cleanup behavior on unmount — training data consensus, should verify during implementation

---
*Research completed: 2026-04-06*
*Ready for roadmap: yes*
