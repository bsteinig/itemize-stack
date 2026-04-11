# Phase 06: Graph Page & Core Visualization - Context

**Gathered:** 2026-04-10
**Status:** Ready for planning

<domain>
## Phase Boundary

Full-page force-directed graph visualization using react-force-graph-2d. User navigates from sidebar, sees their inventory as an interactive graph with items, categories, and locations as color-coded nodes connected by typed edges. Canvas fills viewport, nodes cluster organically via d3-force physics. Loading and empty states handled.

</domain>

<decisions>
## Implementation Decisions

### Visual treatment
- **D-01:** Muted/earthy color palette matching Itemize's calm design — 3 distinct but soft colors for item, category, location node types.
- **D-02:** Filled circles with subtle border for all node types — consistent shape, no per-type shape variation.
- **D-03:** Labels shown on all nodes always (not hover-only). Inventory is small enough (<500 items) to show labels without clutter.
- **D-04:** Edges differentiated by opacity/dash style per type — solid for category edges, dashed for parent-child edges, dotted or different opacity for location edges. Subtle, not bold.

### Page layout
- **D-05:** No page header — full viewport graph canvas, Obsidian-style. Graph fills available space within the sidebar layout.
- **D-06:** Dark background (dark gray/near-black) for the graph canvas — nodes pop against dark, Obsidian-style aesthetic.
- **D-07:** Loading state: centered Spinner component with "Loading graph..." text.
- **D-08:** Empty state: friendly illustration/icon + "Add items to see your inventory graph" message when workspace has no items.

### Graph canvas defaults
- **D-09:** Fit-to-content on initial load — auto-zoom so all nodes are visible when graph first renders.
- **D-10:** Let d3-force simulation stabilize naturally (~2-3 seconds) — organic drift into position, no forced freeze.
- **D-11:** Default d3-force physics — no custom tuning in v1, adjust later if needed.
- **D-12:** Scroll wheel zoom + click-drag pan — standard Canvas interaction model.

### Agent's Discretion
- react-force-graph-2d prop configuration and Canvas rendering callbacks
- Query key naming and invalidation wiring
- GraphQL query fragment structure
- Component file organization within the routes/hooks/data directories
- Node size scaling formula (linear vs logarithmic connectionCount mapping)
- Label font size and truncation strategy
- Exact muted color hex values (agent picks, matching Itemize design tokens)

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Frontend patterns (follow these conventions)
- `itemize-web/src/routes/_app/_layout/categories/index.tsx` — Page route pattern: createFileRoute, useApp, query hook, guard, loading, content
- `itemize-web/src/routes/_app/_layout/route.tsx` — Layout wrapper: SidebarProvider + SidebarInset
- `itemize-web/src/constants/sidebar.ts` — Sidebar nav config: sidebarData.navMain array with title/url/icon
- `itemize-web/src/lib/query-keys.ts` — Query key factory pattern (add graphKeys here)
- `itemize-web/src/lib/invalidation-registry.ts` — Mutation invalidation pattern (wire graph cache here)
- `itemize-web/src/lib/graphql-client.ts` — GraphQL client setup (graphql-request with credentials)
- `itemize-web/src/hooks/categories/use-categories-by-workspace.ts` — Query hook pattern: useQuery + graphqlClient.request
- `itemize-web/src/data/fragments/item.ts` — GraphQL query/fragment structure pattern
- `itemize-web/src/components/ui/spinner.tsx` — Loading spinner component

### Backend API (Phase 05 output)
- `itemize-graphql/src/repo/graph.ts` — getGraphData(workspaceId) returns { nodes, edges }
- `itemize-graphql/src/graphql/schema.ts` — GraphData, GraphNode, GraphEdge, GraphNodeType, GraphEdgeType types

### Research (architecture decisions)
- `.planning/research/STACK.md` — react-force-graph-2d recommendation, props API
- `.planning/research/ARCHITECTURE.md` — Component architecture, build order
- `.planning/research/PITFALLS.md` — Re-render thrashing, memory leaks, cleanup

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `useApp()` hook — provides `activeWorkspace` for workspace-scoped queries
- `graphqlClient` — pre-configured GraphQL client with auth cookies
- `Spinner` component — animated loader with Iconify lucide:loader-2
- `Skeleton` component — loading placeholder
- Query key factories — pattern for `graphKeys` to follow
- Invalidation registry — pattern for wiring graph cache invalidation

### Established Patterns
- **Route pattern:** `createFileRoute('/_app/_layout/graph')` with component function
- **Nav pattern:** Add `{ title: 'Graph', url: '/graph', icon: 'lucide:...' }` to `sidebarData.navMain`
- **Data layer:** Fragments in `src/data/fragments/`, types in `src/data/types/`, transformers in `src/data/transformers/`
- **Hooks:** One hook per query in `src/hooks/{entity}/`, returns `useQuery` result
- **Styling:** Tailwind v4, no custom CSS classes

### Integration Points
- New file: `src/routes/_app/_layout/graph.tsx` — page route
- New file: `src/hooks/graph/use-graph-data.ts` — query hook
- New file: `src/data/fragments/graph.ts` — GraphQL query string
- New file: `src/data/types/graph.ts` — TypeScript interfaces for graph data
- Modified file: `src/constants/sidebar.ts` — add Graph nav item
- Modified file: `src/lib/query-keys.ts` — add graphKeys factory
- Modified file: `src/lib/invalidation-registry.ts` — wire graph invalidation
- New dependency: `react-force-graph-2d` — install via pnpm

</code_context>

<specifics>
## Specific Ideas

- Obsidian graph view is the design inspiration — dark canvas, organic layout, glowing nodes
- Node sizing: connectionCount-based, larger = more connections
- Use `nodeCanvasObject` callback for custom Canvas node rendering (filled circle + border + label)
- Use `linkCanvasObject` or link styling props for edge differentiation
- Call `graphRef.current.zoomToFit(400)` after data loads for fit-to-content
- Clean up d3 simulation in useEffect return to prevent memory leaks on navigation

</specifics>

<deferred>
## Deferred Ideas

- Entity type toggles (show/hide categories, locations) — Phase 07
- Click-to-highlight connected nodes — Phase 07
- Double-click to navigate to entity detail — Phase 07
- Legend overlay showing node type colors — Phase 07
- Search/filter within graph — v1.2
- Node thumbnails for items with images — v1.2
- Drag to reposition nodes — v1.2
- Fit-to-screen button — v1.2

</deferred>

---

*Phase: 06-graph-page-core-visualization*
*Context gathered: 2026-04-10*
