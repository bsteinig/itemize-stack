# Phase 07: Graph Interaction & Controls - Context

**Gathered:** 2026-04-12
**Status:** Ready for planning

<domain>
## Phase Boundary

Add interactive behaviors and UI controls to the existing graph page from Phase 06. Hover highlight with neighborhood dimming, click-to-select with persistent ring, double-click to navigate to entity detail pages, toggle switches for category/location visibility, and a color legend. All modifications are to the existing `graph.tsx` route component plus new overlay UI components.

</domain>

<decisions>
## Implementation Decisions

### Highlight & selection behavior
- **D-01:** Hover dims unrelated nodes to ~20% opacity; highlighted node and its direct neighbors stay at full brightness.
- **D-02:** Connected edges thicken/brighten on hover; unconnected edges dim to match dimmed nodes (~20% opacity).
- **D-03:** Click-to-select shows a subtle ring/outline on the clicked node, persistent until clicking elsewhere or the canvas background.
- **D-04:** Double-click navigates immediately to entity detail page — items→`/items/$id`, categories→`/categories`, locations→`/locations`. No popover, no animation.

### Toggle controls UI
- **D-05:** Floating panel in the top-right corner of the canvas — small, semi-transparent, always visible.
- **D-06:** Simple toggle switches with labels ("Categories" / "Locations"). Both default to ON.
- **D-07:** Toggling off a node type triggers smooth re-layout — remaining nodes redistribute naturally as the force simulation re-runs.

### Legend design
- **D-08:** Legend positioned in the bottom-left corner of the canvas — standard map legend position.
- **D-09:** Small color dots + labels ("Items", "Categories", "Locations") — minimal, matches node circles.
- **D-10:** Semi-transparent dark background matching the canvas — subtle, doesn't compete with graph.

### Agent's Discretion
- Canvas overlay positioning (z-index, padding, margins)
- Hover/click event handler implementation (react-force-graph-2d callbacks)
- Toggle state management (useState vs component state)
- Re-layout behavior when toggling (reheat simulation vs restart)
- TanStack Router navigation method for double-click
- Legend visibility when node type is toggled off (gray out or hide)

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Phase 06 output (modify this file)
- `itemize-web/src/routes/_app/_layout/graph.tsx` — Existing graph page with ForceGraph2D, node rendering callbacks, dark canvas, loading/empty states

### Frontend patterns
- `itemize-web/src/routes/_app/_layout/items/index.tsx` — TanStack Router navigation pattern (useNavigate)
- `itemize-web/src/components/ui/` — shadcn/ui component library (may have Switch component)

### Prior context
- `.planning/phases/06-graph-page-core-visualization/06-CONTEXT.md` — Visual decisions (colors, node shapes, edge styles, canvas background)
- `.planning/phases/05-backend-graph-api/05-CONTEXT.md` — Data shape decisions (node fields, edge types)

### Research
- `.planning/research/STACK.md` — react-force-graph-2d props API including interaction callbacks
- `.planning/research/PITFALLS.md` — Re-render thrashing mitigation

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `ForceGraph2D` component already in graph.tsx with `nodeCanvasObject` callback — extend for highlight rendering
- `useNavigate` from `@tanstack/react-router` — for double-click navigation
- `Switch` component from shadcn/ui (if installed) — for toggles
- Existing `NODE_COLORS` constant — reuse for legend dots
- `useApp()` hook — active workspace context

### react-force-graph-2d Interaction Props
- `onNodeHover` — callback for hover events
- `onNodeClick` — callback for click events
- `nodeCanvasObject` — custom Canvas rendering (already used, extend for highlight state)
- `linkDirectionalParticles` — optional visual feedback on hover
- `cooldownTicks` / `d3ReheatSimulation` — for re-layout after toggle

### Integration Points
- Modified file: `itemize-web/src/routes/_app/_layout/graph.tsx` — add hover/click/double-click handlers, toggle state, legend component
- Possibly new file: `itemize-web/src/components/graph/graph-controls.tsx` — floating toggle panel
- Possibly new file: `itemize-web/src/components/graph/graph-legend.tsx` — legend overlay

</code_context>

<deferred>
## Deferred Ideas

- Search/filter within graph — v1.2
- Node thumbnails for items with images — v1.2
- Drag to reposition nodes — v1.2
- Fit-to-screen button — v1.2
- Tag nodes and edges — v1.2
- Edge labels or tooltips — v1.2

</deferred>

---

*Phase: 07-graph-interaction-controls*
*Context gathered: 2026-04-12*
