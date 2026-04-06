# Pitfalls Research

**Domain:** Force-directed graph visualization added to existing React/GraphQL inventory app
**Researched:** 2025-07-20
**Confidence:** HIGH (graph visualization is well-studied; pitfalls mapped to Itemize's specific React 19 + TanStack + Mercurius + PostgreSQL architecture)

## Critical Pitfalls

### Pitfall 1: React Re-render Thrashing from Force Simulation State

**What goes wrong:**
Force-directed graph layouts run a physics simulation via `requestAnimationFrame`, updating node positions ~60 times per second during layout settlement. If node position data lives in React state (`useState` or a store), every tick triggers a full re-render cascade through the component tree. At 1000 nodes, this means 60 re-renders/sec × potentially thousands of React component reconciliations = frozen UI. The graph stutters, the browser tab becomes unresponsive, and interaction becomes impossible.

**Why it happens:**
React developers' instinct is to put everything in React state. Graph libraries like d3-force return mutable position data on each simulation tick. Naively doing `setNodes(simulation.nodes())` in the `tick` handler puts the hot loop into React's reconciliation cycle. React 19's concurrent features don't help because the positions change every frame — there's no way to batch or defer 60fps position updates through a VDOM diffing pass.

**How to avoid:**
- **Keep simulation state OUTSIDE React.** Use a `useRef` to hold the d3-force simulation and node/edge arrays. The simulation mutates positions in-place; React never sees these changes.
- **Render to Canvas or WebGL, not SVG/DOM.** Use `<canvas>` with a `useRef` and draw directly in the `tick` callback. This bypasses React's DOM reconciliation entirely. Libraries like `react-force-graph-2d` (which wraps `force-graph` + `d3-force`) do this internally — they render to Canvas while exposing a React component API.
- **Only update React state for discrete user interactions** (node selection, hover state, filter toggles) — never for continuous position changes.
- If using a wrapper library (react-force-graph), let it own the rendering. Don't try to "sync" its internal state back into React state.

```typescript
// ❌ WRONG: Simulation state in React
const [nodes, setNodes] = useState(initialNodes);
useEffect(() => {
  const sim = d3.forceSimulation(nodes);
  sim.on('tick', () => setNodes([...sim.nodes()])); // 60 re-renders/sec!
}, []);

// ✅ CORRECT: Simulation state in ref, render to canvas
const canvasRef = useRef<HTMLCanvasElement>(null);
const simRef = useRef<d3.Simulation>();
useEffect(() => {
  simRef.current = d3.forceSimulation(nodesData);
  simRef.current.on('tick', () => {
    const ctx = canvasRef.current?.getContext('2d');
    if (!ctx) return;
    // Draw directly — React never re-renders
    drawGraph(ctx, simRef.current!.nodes(), edges);
  });
  return () => { simRef.current?.stop(); };
}, [nodesData]);
```

**Warning signs:**
- React DevTools shows the graph component re-rendering 30-60 times per second
- CPU usage spikes to 100% on a single core even with <100 nodes
- Graph animation is janky/stuttery despite low node count
- Browser "Page Unresponsive" warnings when loading the graph

**Phase to address:**
Phase 1 (Core graph component). This is an architectural decision that must be correct from the start — retrofitting from SVG/React-state to Canvas/ref is a complete rewrite.

---

### Pitfall 2: Over-fetching Graph Data Through Existing Entity Queries

**What goes wrong:**
The graph needs `{id, name, type, categoryId, locationId, parentId, tags}` per item — roughly 7 fields. But reusing the existing `ITEM_LIST_FIELDS` GraphQL fragment fetches 15+ fields per item including `description`, `asset`, `assetType`, `quantity`, `condition`, `rfidTag`, `favorite`, `createdAt`, `updatedAt`, `accessedAt`, `deleted`, `privacy`, plus nested `parent`, `category`, `location`, and `owner` objects with their own fields. For 5000 items, this means transferring ~10x more data than needed. Similarly, reusing the existing `items(workspaceId)` + `categories(workspaceId)` + `locations(workspaceId)` as three separate queries means three round trips and duplicate data (categories and locations appear both as standalone results AND nested within items).

**Why it happens:**
The existing `ITEM_LIST_FIELDS`, `ITEMS_BY_WORKSPACE_QUERY`, and individual entity queries in `src/data/fragments/` were designed for list views and detail pages, not graph construction. The natural instinct is to reuse existing hooks (`useItemsByWorkspace`, etc.) to avoid "duplicating" queries. But graph visualization has fundamentally different data needs: it needs ALL entities with MINIMAL fields in ONE request, while list views need SOME entities with RICH fields in paginated requests.

**How to avoid:**
- **Create a dedicated `graphData` GraphQL query** that returns exactly the graph structure in a single round trip:

```graphql
query GraphData($workspaceId: ID!) {
  graphData(workspaceId: $workspaceId) {
    nodes {
      id
      type        # item | category | location
      label       # name
      categoryId  # null for non-items
      locationId  # null for non-items
      parentId    # null for non-items
      tagIds      # for tag edges
      connectionCount  # precomputed for node sizing
    }
    edges {
      source
      target
      type        # category | location | parent | tag
    }
  }
}
```

- **Implement a purpose-built repository function** (following the existing repo pattern in `src/repo/`) that joins items + categories + locations + tag_instances in a single SQL query, returning only the fields the graph needs.
- **Use a separate TanStack Query key** (e.g., `graphKeys.data(workspaceId)`) so graph data caching doesn't interfere with list/detail caching.

**Warning signs:**
- Network tab shows 500KB+ payload for graph data
- Graph page makes 3+ sequential GraphQL requests before rendering
- Graph data hook reuses `ITEM_LIST_FIELDS` or `ITEM_DETAIL_FIELDS`
- Initial graph load takes >2 seconds on a workspace with 500 items

**Phase to address:**
Phase 1 (Backend API). Design the graph-specific query as the FIRST backend task. The entire frontend graph component depends on having the right data shape.

---

### Pitfall 3: Memory Leaks from Uncleared Simulation and Canvas Contexts

**What goes wrong:**
Force simulation (`d3.forceSimulation`) runs an internal timer via `requestAnimationFrame`. Canvas/WebGL contexts hold GPU-allocated memory. When the user navigates away from the graph page (via TanStack Router) and the component unmounts, if the simulation isn't explicitly stopped and the canvas/WebGL context isn't released, the simulation continues running in the background consuming CPU, and the context stays allocated consuming memory. Each navigation to/from the graph page allocates a NEW simulation and canvas context without releasing the old ones. After several visits, the tab's memory climbs by 50-200MB and CPU usage accumulates from phantom simulations.

**Why it happens:**
TanStack Router keeps unmounted route components in a "deactivated" state for fast back-navigation (depending on configuration). Even without this, `d3.forceSimulation` uses `d3-timer` internally, which registers with the global animation frame loop — it doesn't automatically stop when the DOM element is removed. Developers test with a single page load and never observe the leak because it only manifests after multiple navigations.

**How to avoid:**
- **Always stop the simulation in the cleanup function of `useEffect`:**

```typescript
useEffect(() => {
  const simulation = d3.forceSimulation(nodes)
    .force('charge', d3.forceManyBody())
    .force('link', d3.forceLink(edges));

  return () => {
    simulation.stop(); // CRITICAL: stops the d3-timer
    simulation.on('tick', null); // Remove tick handler reference
  };
}, []);
```

- **For WebGL (if using react-force-graph-3d or Three.js):** Dispose the WebGL renderer explicitly:
```typescript
return () => {
  renderer.dispose();
  renderer.forceContextLoss(); // Release GPU memory
};
```

- **Cancel any `requestAnimationFrame` IDs** stored in refs.
- **If using react-force-graph:** Call the component's cleanup method or ensure the ref is nulled. Verify the library handles cleanup on unmount (react-force-graph-2d generally does, but test explicitly).
- **Test the leak:** Open the graph page, navigate away, come back, repeat 10 times. Check Chrome's Task Manager for the tab's memory trend. It should stay flat, not climb.

**Warning signs:**
- Tab memory grows by 20-50MB each time the user visits the graph page
- CPU usage stays elevated even after leaving the graph page
- Console warnings about "detached HTMLCanvasElement" in memory snapshots
- Fan spins up after navigating to/from the graph multiple times

**Phase to address:**
Phase 1 (Core graph component). Build the cleanup into the component from day one. Add a manual test case: "navigate to graph, navigate away, repeat 10x, check memory."

---

### Pitfall 4: Choosing SVG Rendering for a Dataset That Will Exceed 500 Nodes

**What goes wrong:**
SVG renders each node and edge as a separate DOM element. At 500 nodes with 1500 edges, that's 2000+ DOM elements all participating in the browser's layout engine, CSS cascade, and hit testing. Performance degrades quadratically: 100 nodes is smooth, 500 is sluggish, 1000+ is unusable. Pan/zoom becomes jerky, hover events lag, and the page freezes during initial layout. This is especially bad because the project targets 100-10,000 nodes.

**Why it happens:**
D3's default bindings (`d3-selection`) manipulate SVG/HTML DOM elements. Most d3-force tutorials use SVG. It's the path of least resistance — SVG is inspectable in DevTools, styleable with CSS, and familiar. Canvas requires a fundamentally different approach (imperative drawing, manual hit testing). Developers start with SVG for "simplicity," hit the wall at a few hundred nodes, and face a complete rewrite.

**How to avoid:**
- **Use Canvas (2D) as the default renderer.** Canvas draws pixels to a bitmap — 10,000 elements cost the same as drawing 10,000 shapes in one paint operation. There's no DOM overhead.
- **Use WebGL only if you need 50,000+ nodes** or 3D effects. WebGL adds GPU acceleration but much more complexity (shader programs, buffer management). For 10,000 2D nodes, Canvas is sufficient.
- **Implement hit testing manually** with `canvas.getContext('2d').isPointInPath()` or spatial indexing (quadtree). d3-quadtree is built for this — it provides O(log n) nearest-neighbor lookup for click/hover detection on Canvas.
- **react-force-graph-2d** uses Canvas internally and handles hit testing. If building raw d3-force, use Canvas from the start.

**Warning signs:**
- You're binding `d3.forceSimulation` output to `<circle>` or `<line>` SVG elements
- Performance is fine with 50-test-node mock data but untested at 1000+
- You're using CSS hover selectors on graph elements (only works with SVG/DOM)

**Phase to address:**
Phase 1 (Core graph component). Canvas vs SVG is a non-reversible architecture decision. Choose Canvas on day one.

---

### Pitfall 5: Force Layout Instability — Chaotic Initial Render and Perpetual Motion

**What goes wrong:**
Two related problems:
1. **Chaotic initial render:** Force simulation starts with random initial positions. For the first 1-3 seconds, nodes fly around chaotically before settling into a stable layout. Users see an explosion of dots scattering and slowly coalescing. This looks broken, not deliberate.
2. **Perpetual motion:** If `alphaDecay` is too low or `alphaMin` is too high, the simulation never fully settles — nodes keep drifting slightly, edges keep bouncing. This wastes CPU/battery and makes precise clicking difficult because targets move under the cursor.

**Why it happens:**
d3-force uses a simulated annealing approach: `alpha` starts at 1.0 and decays toward `alphaMin` (default 0.001) by `alphaDecay` (default ~0.0228) per tick. The simulation "cools" over ~300 ticks (~5 seconds). During cooling, the layout is unstable. Developers either don't configure the cooling parameters, or they set `alphaDecay` too low ("I want smoother animation") which means the simulation runs for 30+ seconds before settling.

**How to avoid:**
- **Pre-compute or warm up the layout before rendering.** Run the simulation silently (without rendering) for N ticks, then show the result:
```typescript
const simulation = d3.forceSimulation(nodes)
  .force('charge', d3.forceManyBody().strength(-50))
  .force('link', d3.forceLink(edges).id(d => d.id))
  .stop(); // Don't start the timer

// Run 300 ticks synchronously (instant, no animation)
for (let i = 0; i < 300; i++) simulation.tick();

// NOW render the settled positions, then optionally restart for fine-tuning
renderGraph(simulation.nodes());
simulation.restart().alpha(0.1); // Gentle fine-tuning from near-settled state
```
- **Set appropriate cooling parameters:**
  - `alphaDecay(0.02)` — settles in ~5 seconds (good default)
  - `alphaMin(0.01)` — stops sooner than default, saves CPU
  - `velocityDecay(0.4)` — reduces oscillation/bouncing
- **Show a loading/settling indicator** during the first second, then crossfade to the graph.
- **Freeze the simulation after settling.** Once `alpha < alphaMin`, call `simulation.stop()`. Only restart on user interaction (drag) or data change.

**Warning signs:**
- Graph page shows nodes exploding outward for 2-3 seconds on load
- Nodes never stop moving completely — there's always slight drift
- `alpha()` never reaches below 0.01 in your debugging logs
- Laptop fan turns on when the graph page is left open idle

**Phase to address:**
Phase 1 (Core graph component). Configure simulation parameters as part of initial implementation. Pre-computation can be added in the same phase.

---

### Pitfall 6: Click-vs-Drag Ambiguity Breaking Both Selection and Pan

**What goes wrong:**
On a Canvas-rendered graph, clicking a node (to highlight it) and dragging the canvas (to pan) both start with `mousedown`. Dragging a node (to reposition it) ALSO starts with `mousedown` on a node. Without careful disambiguation:
- Clicking a node triggers a drag start, causing the node to jerk
- Short drags (small mouse movements during click) register as clicks
- Double-click to navigate accidentally triggers two single-clicks first, causing flash-highlight then navigate
- On mobile: tap vs pan vs pinch-to-zoom have the same ambiguity but worse (fat-finger, no hover)

**Why it happens:**
Canvas doesn't have native event delegation like SVG/DOM. All events fire on the `<canvas>` element itself, and you must manually determine what was "clicked" via hit testing. The library or custom code must distinguish between: (a) click on node, (b) click on empty space, (c) drag to pan, (d) drag a node, (e) double-click to navigate. These share the same initial event (`mousedown`/`pointerdown`).

**How to avoid:**
- **Use distance and time thresholds to distinguish click from drag:**
```typescript
const CLICK_THRESHOLD_PX = 5;
const CLICK_THRESHOLD_MS = 200;
let startPos: {x: number, y: number} | null = null;
let startTime = 0;

onPointerDown(e) {
  startPos = { x: e.clientX, y: e.clientY };
  startTime = Date.now();
}

onPointerUp(e) {
  const distance = Math.hypot(e.clientX - startPos!.x, e.clientY - startPos!.y);
  const duration = Date.now() - startTime;
  if (distance < CLICK_THRESHOLD_PX && duration < CLICK_THRESHOLD_MS) {
    handleClick(e); // True click
  }
}
```
- **Use a double-click delay** with `setTimeout` to distinguish single-click (highlight) from double-click (navigate). Wait ~300ms after single-click before committing to highlight. If a second click comes, cancel the highlight and navigate instead.
- **react-force-graph-2d handles this** with `onNodeClick`, `onNodeDragStart`, `onNodeDragEnd` callbacks that already disambiguate. Use the library's built-in event handling rather than layering your own.
- **On touch:** Use `pointerdown`/`pointermove`/`pointerup` (Pointer Events API) which unifies mouse and touch. Set `touch-action: none` on the canvas to prevent browser scroll/zoom from competing.

**Warning signs:**
- Users report "I can't click nodes, they always drag"
- Double-clicking sometimes highlights then navigates, sometimes only highlights
- Mobile users can't interact at all — touch events scroll the page instead
- Graph panning is triggered by tiny mouse movements during intended clicks

**Phase to address:**
Phase 2 (Interaction layer). Build on top of the core rendering from Phase 1. If using react-force-graph-2d, most of this is handled, but test on touch devices explicitly.

---

### Pitfall 7: Soft-Deleted Entities Appearing as Ghost Nodes

**What goes wrong:**
The graph shows nodes for soft-deleted items, categories, or locations. This manifests in two ways:
1. **Direct inclusion:** The graph query doesn't filter `WHERE deleted = false`, so deleted entities appear as nodes.
2. **Dangling references:** An item references a soft-deleted category or location. The item's `categoryId` still points to the deleted entity. The graph shows an edge to a node that shouldn't exist, or worse, shows an edge to nowhere (the category node is filtered but the item's `categoryId` FK still exists).

This is specific to Itemize's soft-deletion pattern. All three entity types (`items`, `categories`, `locations`) have `deleted` boolean columns. The existing repo functions (e.g., `findItemsByWorkspaceId`) already filter `deleted = false`, but a new graph-specific query might not replicate this filtering.

**Why it happens:**
- New graph queries are written directly with Drizzle instead of going through the existing repo layer that has soft-delete filtering baked in.
- Edges are derived from FK columns (`categoryId`, `locationId`, `parentId`) which don't get nullified on soft-delete — only the referenced entity's `deleted` flag changes.
- Developers test with clean data (no deletions) and never see the issue until production.

**How to avoid:**
- **Always filter `deleted = false`** in the graph data query. Follow the existing repo pattern — look at how `findItemsByWorkspaceId` does it:
```typescript
// Follow existing pattern: always filter deleted
const graphItems = await db.select({
  id: items.id,
  name: items.name,
  categoryId: items.categoryId,
  locationId: items.locationId,
  parentId: items.parentId,
})
.from(items)
.where(and(
  eq(items.workspaceId, workspaceId),
  eq(items.deleted, false),  // CRITICAL
));
```
- **Validate edges against the node set.** After fetching nodes, only include edges where BOTH source and target exist in the filtered node set. An item pointing to a deleted category should NOT produce an edge:
```typescript
const nodeIds = new Set(nodes.map(n => n.id));
const validEdges = rawEdges.filter(e => nodeIds.has(e.source) && nodeIds.has(e.target));
```
- **Add a test case:** Create an item, soft-delete its category, fetch graph data, verify the category node is absent AND the item→category edge is absent.

**Warning signs:**
- Graph shows nodes that don't appear in the regular item/category/location lists
- Clicking a graph node navigates to a 404 or "deleted entity" page
- Node count in graph doesn't match counts on the dashboard
- Edges pointing to invisible/missing nodes

**Phase to address:**
Phase 1 (Backend graph query). Bake soft-delete filtering and edge validation into the graph data resolver from the start.

---

### Pitfall 8: Graph Data Stale After CRUD Operations on Other Pages

**What goes wrong:**
User opens the graph page, views the graph, navigates to items list, creates a new item with a category and location, navigates back to graph — the new item isn't there. Or: deletes an item, goes back to graph, the deleted item is still a node. TanStack Query caches the graph data from the first fetch and serves it on subsequent visits. The existing `invalidationRegistry` doesn't know about `graphKeys` because graph data is new, so mutations on items/categories/locations don't invalidate the graph cache.

**Why it happens:**
Itemize has a well-structured invalidation registry (`src/lib/invalidation-registry.ts`) with mutation types like `createItem`, `deleteItem`, `createCategory`, etc. Each mutation type specifies which query keys to invalidate. But `graphKeys` don't exist yet, and adding a new query type without wiring it into every relevant mutation is easy to forget. There are 20+ mutation types that could affect graph data.

**How to avoid:**
- **Add `graphKeys` to the query key factory:**
```typescript
export const graphKeys = {
  all: () => ['graph'] as const,
  data: (workspaceId: string) => ['graph', 'data', workspaceId] as const,
};
```
- **Add graph invalidation to the invalidation registry** for ALL entity mutations. Since the graph shows all entity types, almost every mutation affects it:
```typescript
// In invalidation-registry.ts, add to each entity mutation:
createItem: (queryClient, data, variables) => {
  // ...existing invalidations...
  queryClient.invalidateQueries({ queryKey: graphKeys.all() });
},
// Same for updateItem, deleteItem, createCategory, etc.
```
- **Consider `staleTime` for graph data** instead of aggressive invalidation. Graph data can tolerate being 30-60 seconds stale — it's a visualization, not a real-time dashboard. Set `staleTime: 60_000` on the graph query so TanStack Query only refetches on window focus or explicit invalidation, not on every mount.
- **Alternatively, use a broad invalidation approach:** Instead of wiring every mutation, invalidate `graphKeys.all()` whenever ANY entity list is invalidated (items, categories, locations, tags). This is coarser but ensures coverage.

**Warning signs:**
- Graph doesn't update after CRUD operations until full page refresh
- Adding an item on the items page doesn't show in the graph immediately
- Tests pass for individual CRUD but graph data is stale in integration tests

**Phase to address:**
Phase 1 (Frontend data layer). Wire up invalidation when creating the graph data hook, not as an afterthought.

## Technical Debt Patterns

| Shortcut | Immediate Benefit | Long-term Cost | When Acceptable |
|----------|-------------------|----------------|-----------------|
| Reusing existing `items`/`categories`/`locations` queries for graph data | No new backend code, works immediately | 3-10x over-fetching, 3 round trips instead of 1, poor performance at scale | Never — the data shape mismatch is fundamental. Build the dedicated query from the start. |
| Using SVG rendering with d3-selection for "simpler" initial implementation | Easier debugging, CSS styling, familiar pattern | Complete rewrite needed at 500+ nodes, performance cliff is sudden | Only if the workspace will NEVER exceed 200 items — unlikely given Itemize's purpose |
| Putting graph filter state (toggles, search) in URL search params | Shareable/bookmarkable graph views | URL updates trigger TanStack Router re-renders which can reset graph viewport/simulation | Acceptable IF graph component is isolated behind `React.memo` and simulation state is in refs, not React state |
| Skipping the dedicated graph data resolver and computing edges client-side | No backend changes needed | Client must fetch all entities with relationships, compute edges in JS, blocks rendering while processing | Never at scale — server-side edge computation is trivial SQL and eliminates client-side work |
| Using `setTimeout` for double-click detection instead of proper pointer event handling | Quick implementation | Adds 300ms delay to all single-clicks, making the UI feel sluggish | Only for prototype. Replace with proper gesture detection before shipping. |

## Integration Gotchas

Specific to integrating graph visualization into Itemize's existing architecture.

| Integration | Common Mistake | Correct Approach |
|-------------|----------------|------------------|
| TanStack Router file-based routing | Creating the graph route as a heavy component that bundles the graph library in the main chunk | Use `route.lazy()` / lazy route loading. Graph libraries (d3-force, react-force-graph) are 100-300KB — they should only load when the user navigates to the graph page. Put the graph component in a `_app/_layout/graph.lazy.tsx` file. |
| TanStack Query + graph data | Using `suspense: true` on graph query, showing fallback for every refetch | Use `useQuery` (not `useSuspenseQuery`) for graph data. Show the previous graph during background refetches with `placeholderData: keepPreviousData`. A blank screen on every refetch is jarring for a visualization. |
| DataLoader batch loading | Creating a new batch loader for graph data | Don't use DataLoaders for graph data. DataLoaders solve N+1 in nested GraphQL field resolution. Graph data should be a SINGLE flat query that returns all nodes/edges in one response — no nesting, no per-field resolution. A single Drizzle query with joins is more efficient than DataLoader batching. |
| Existing `graphql-request` client | Making multiple sequential requests for graph data | Use a single `graphData(workspaceId)` query. If graph needs data from multiple entity types, solve it server-side in the resolver, not client-side with multiple `graphqlClient.request()` calls. |
| Workspace scoping (multi-tenancy) | Forgetting `workspaceId` filter in graph query | The graph resolver MUST accept and enforce `workspaceId`. Follow the same pattern as `findItemsByWorkspaceId` — workspace scoping is a security boundary, not just a filter. Test: user A should NOT see user B's graph data even if they share a GraphQL endpoint. |
| Canvas element in responsive layout | Fixed canvas dimensions that don't adapt to container resize | Use `ResizeObserver` on the canvas container. When the sidebar collapses or window resizes, update `canvas.width` and `canvas.height` to match. Fixed dimensions cause blurry rendering (if too small) or wasted GPU memory (if too large). react-force-graph handles this if you pass `width`/`height` props reactively. |
| Existing sidebar navigation | Adding graph route but not updating sidebar/breadcrumb components | Add the graph link to the existing sidebar nav component alongside Dashboard, Items, Categories, Locations, Tags. Follow the existing routing pattern in `_app/_layout/route.tsx`. |

## Performance Traps

| Trap | Symptoms | Prevention | When It Breaks |
|------|----------|------------|----------------|
| Recomputing force layout on every filter toggle | Toggling Categories on/off restarts simulation from scratch — nodes fly around then resettle | Maintain stable positions for persistent nodes. When toggling category nodes: hide/show them but keep their positions in the simulation data. Only run layout for truly new nodes. | Noticeable at 200+ nodes — toggle lag of 2-5 seconds |
| Fetching full entity payloads for graph | Network transfer dominates load time. 5000 items × 2KB each = 10MB response. | Dedicated graph query returning only `id`, `name`, `type`, `connectionCount`, edge references (~50 bytes/node). Target: 5000 nodes < 500KB. | Noticeable at 1000+ nodes on slow connections (3G/4G) |
| Running force simulation on main thread with 5000+ nodes | Frame drops during simulation settlement. UI freezes. Input events delayed. | For <5000 nodes: use `d3-force` on main thread with pre-computed layout (300 ticks synchronously before first render). For 5000+: consider Web Worker for simulation (d3-force is pure computation, no DOM needed). react-force-graph supports `d3AlphaDecay` and `warmupTicks` props. | 5000+ nodes on mid-range hardware |
| Re-creating entire graph on data change (TanStack Query refetch) | Every invalidation causes graph to rebuild from scratch — simulation restarts, viewport resets, selection lost | Diff incoming data against current graph. Only add/remove changed nodes. Preserve simulation positions for unchanged nodes. Use TanStack Query's `structuralSharing` (enabled by default) to detect when data hasn't actually changed. | Noticeable with frequent mutations or refocusing the browser tab |
| Drawing every edge as a visible line | At 5000 items × ~3 edges each = 15,000 edges. Even on Canvas, drawing 15,000 lines per frame at 60fps is expensive. | Draw edges only for highlighted/selected nodes and their neighbors. Or reduce edge opacity to near-transparent for non-highlighted edges and batch-draw them as a single path. | 10,000+ edges visible simultaneously |
| No node-count-based degradation strategy | Workspace grows from 100 to 10,000 items. Graph that worked fine at launch now freezes. | Implement tiered rendering: <500 nodes → full animation + all edges visible; 500-2000 → pre-computed layout + edges on hover only; 2000+ → clustered view or paginated sampling. Show node count and warn users when approaching limits. | 2000+ nodes without degradation |

## Security Mistakes

| Mistake | Risk | Prevention |
|---------|------|------------|
| Graph query bypasses workspace authorization | User could see another workspace's items/categories/locations in the graph by manipulating the `workspaceId` variable | The graph resolver must verify the authenticated user is a member of the requested workspace, same as existing queries. Follow the pattern in existing resolvers that check `context.auth.workspaceId` or validate membership. |
| Returning sensitive fields in graph data | Graph data payload includes fields like `rfidTag`, user emails, or full descriptions that are visible in network inspector | Graph query should return ONLY visualization-relevant fields: `id`, `name`, `type`, `connectionCount`. No metadata values, no descriptions, no user data. |
| Client-side workspace filtering instead of server-side | All workspaces' data fetched, client filters by workspaceId | Always enforce workspace scoping in the SQL WHERE clause, never trust client-side filtering |

## UX Pitfalls

| Pitfall | User Impact | Better Approach |
|---------|-------------|-----------------|
| No loading state during simulation settlement | User sees a chaotic explosion of dots for 2-3 seconds, thinks the page is broken | Show a subtle spinner/skeleton while pre-computing layout (300 ticks), then render the settled graph with a fade-in transition |
| Highlighting state not visually obvious | User clicks a node but can't tell what's highlighted because color change is too subtle against the existing color-coding | Use three visual signals simultaneously: (1) increase selected node size by 50%, (2) dim all non-connected nodes to 30% opacity, (3) thicken edges to connected neighbors. Don't rely on color alone — nodes are already color-coded by type. |
| Double-click navigation without confirmation | User accidentally double-clicks while trying to click, gets navigated away from graph, loses their viewport position and any exploration state | Show a tooltip/popover on single-click with entity name + "View details" button. Reserve double-click for navigation but also provide the click-to-tooltip path. When navigating back, restore graph viewport state from session storage. |
| Category/Location toggles cause graph to jump | Toggling categories on/off re-runs the layout, causing all nodes to shift position — the user's mental map of where things are is destroyed | When hiding nodes, fade them out and maintain their force contribution (but invisible). When showing, fade them in at their previously-computed positions. The remaining nodes shouldn't move when others are toggled. |
| No empty state for new workspaces | User with 0-2 items sees a nearly empty canvas with one or two lonely dots | Show an encouraging empty state: "Your inventory graph will grow as you add items. Start by adding a few items!" with a link to the add-item page. Below ~10 nodes, show a simpler list/grid view instead of a graph. |
| Touch targets too small on mobile | Nodes rendered at same pixel size on mobile as desktop — 8px circle is nearly impossible to tap on a phone | Scale minimum node size based on device: minimum 44×44 CSS pixels on touch devices (WCAG 2.5.5). Use `window.matchMedia('(pointer: coarse)')` to detect touch. Increase tap target with invisible hit area larger than visual node. |

## "Looks Done But Isn't" Checklist

Things that appear complete but are missing critical pieces.

- [ ] **Graph renders nodes:** Often missing edge rendering — nodes show but no lines between them. Verify edges are drawn and visible.
- [ ] **Click to highlight works:** Often missing "click empty space to deselect." Verify users can clear selection.
- [ ] **Node toggle works:** Often missing edge cleanup when category/location nodes are hidden. Verify edges connected to hidden nodes are also hidden.
- [ ] **Graph looks good at 50 test nodes:** Often missing performance at 1000+. Load test with 1000-5000 nodes BEFORE calling the graph "done."
- [ ] **Force layout settles nicely:** Often missing the INITIAL chaotic phase. Verify what the FIRST render looks like (the explosion), not just the settled state.
- [ ] **Navigation works (double-click):** Often missing viewport state restoration on back-navigation. Verify: graph → detail → back → graph is in same viewport position.
- [ ] **Responsive width works:** Often missing canvas DPI scaling on high-DPI screens. Verify the graph isn't blurry on Retina/HiDPI displays (canvas must be sized at `devicePixelRatio` × CSS pixels).
- [ ] **Workspace scoping works:** Often missing cross-workspace isolation test. Verify: switch workspace → graph shows ONLY the new workspace's data, not cached data from previous workspace.
- [ ] **Cache invalidation works:** Often missing the mutation→graph staleness chain. Verify: create item in items page → navigate to graph → new item appears WITHOUT manual refresh.
- [ ] **Cleanup works on unmount:** Often missing memory leak on navigation. Verify: navigate to graph 10 times in Chrome DevTools → memory doesn't climb.

## Recovery Strategies

When pitfalls occur despite prevention, how to recover.

| Pitfall | Recovery Cost | Recovery Steps |
|---------|---------------|----------------|
| SVG rendering chosen, hits performance wall at 500 nodes | HIGH | Near-complete rewrite of rendering layer. Salvage: data fetching, simulation config, event handling logic. Replace: all rendering code, hit testing. Budget 3-5 days. |
| Simulation state in React state | HIGH | Restructure component to use refs for simulation, canvas for rendering. Every component that reads graph positions must change. Budget 2-3 days. |
| Memory leak from uncleared simulation | LOW | Add `simulation.stop()` and context cleanup to `useEffect` return. One-line fix per leak source. Budget 1-2 hours. |
| Over-fetching graph data | MEDIUM | Create dedicated graph query (backend resolver + frontend hook). Existing entity queries stay unchanged. Budget 1-2 days. |
| Stale graph data after mutations | LOW | Add `graphKeys.all()` to invalidation registry entries. Mechanical change to `invalidation-registry.ts`. Budget 1-2 hours. |
| Ghost nodes from soft-deleted entities | LOW | Add `deleted = false` filter to graph query, add edge validation. Budget 1-2 hours. |
| Click/drag ambiguity | MEDIUM | Implement proper pointer event handling with distance/time thresholds. May need to replace event handlers across the component. Budget 1 day. |
| Force layout instability (chaotic initial render) | LOW | Add pre-computation loop (300 ticks synchronously before render). Budget 2-4 hours. |

## Pitfall-to-Phase Mapping

| Pitfall | Prevention Phase | Verification |
|---------|------------------|--------------|
| React re-render thrashing (P1) | Phase 1 — Core graph component | React DevTools profiler shows 0 re-renders during simulation ticks |
| Over-fetching graph data (P2) | Phase 1 — Backend graph query | Network payload <500KB for 5000 nodes, single GraphQL request |
| Memory leaks (P3) | Phase 1 — Core graph component | Navigate to/from graph 10x, memory delta <5MB in Chrome Task Manager |
| SVG rendering at scale (P4) | Phase 1 — Core graph component | Graph uses `<canvas>`, not SVG `<circle>`/`<line>` elements |
| Force layout instability (P5) | Phase 1 — Core graph component | First visible frame shows settled layout, no chaotic explosion |
| Click/drag ambiguity (P6) | Phase 2 — Interaction layer | Touch device testing: tap selects node, pan doesn't trigger click |
| Ghost nodes from soft-delete (P7) | Phase 1 — Backend graph query | Test case: soft-delete entity → not in graph data response |
| Stale graph data (P8) | Phase 1 — Frontend data hook | Test case: create item → navigate to graph → item visible without refresh |

## Sources

- d3-force simulation mechanics: d3-force documentation (d3.forceSimulation, alpha, alphaDecay, alphaMin) — HIGH confidence (foundational library, stable API since d3 v4)
- Canvas vs SVG performance characteristics: Widely documented in web performance literature; Canvas bypasses DOM for rendering — HIGH confidence
- react-force-graph-2d internal architecture: Based on `force-graph` library which wraps `d3-force` + Canvas rendering — MEDIUM confidence (verified library exists, internal details from training data)
- TanStack Query cache invalidation patterns: Verified from existing codebase `invalidation-registry.ts` and `query-keys.ts` — HIGH confidence
- TanStack Router lazy loading: File-based routing with `.lazy.tsx` convention — HIGH confidence (used in existing codebase)
- Pointer Events API for unified mouse/touch handling: W3C spec, widely supported — HIGH confidence
- WCAG 2.5.5 touch target minimum (44×44px): W3C WCAG 2.1 specification — HIGH confidence
- Drizzle ORM query patterns: Verified from existing `src/repo/` files in codebase — HIGH confidence
- DataLoader batching mechanics: Verified from existing `src/loaders/index.ts` in codebase — HIGH confidence
- d3-quadtree for spatial indexing / hit testing: d3 documentation — HIGH confidence
- Web Worker offloading for computation: Web Workers API, applicable since d3-force is pure JS computation — MEDIUM confidence (approach is sound, implementation details need validation)
- `ResizeObserver` for responsive canvas: MDN Web API, widely supported — HIGH confidence
- Soft-deletion patterns: Verified from Itemize's schema (`deleted` boolean on items, categories, locations tables) — HIGH confidence

---
*Pitfalls research for: Graph visualization milestone (v1.1) — Itemize inventory app*
*Researched: 2025-07-20*
