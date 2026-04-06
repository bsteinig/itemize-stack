# Technology Stack — Graph Visualizer

**Project:** Itemize v1.1 — Graph Visualizer
**Researched:** 2026-07-14
**Scope:** NEW dependencies for force-directed graph visualization. Existing stack (Fastify, Mercurius, Drizzle, React 19, TanStack, shadcn/ui, Tailwind) is not re-evaluated.

---

## Recommended Stack

### Core Graph Library

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| `react-force-graph-2d` | ^1.29.1 | Force-directed graph React component | Best fit for every v1.1 requirement — Canvas rendering, d3-force physics, declarative React props for node sizing/coloring/visibility/click/zoom. 251K downloads/week, actively maintained (last release Feb 2026), peer dep `react: "*"` works with React 19. Single dependency, minutes to integrate. | HIGH |

### Supporting Libraries (already installed — no new deps)

| Library | Purpose in Graph Feature | Notes |
|---------|-------------------------|-------|
| TanStack Query | Fetch graph nodes/edges via GraphQL | Use `useQuery` to fetch, transform response to `{ nodes, links }` shape. |
| TanStack Router | Navigate on double-click | `router.navigate()` from `onNodeClick` handler. |
| Tailwind CSS | Graph page layout, sidebar, controls | Style graph container, toggle buttons, legend. |
| shadcn/ui | Toggle controls, tooltips, badges, legend | `Toggle`, `Badge`, `ToggleGroup` for node type visibility controls. |

### No Other New Libraries Needed

The graph page requires **one new frontend dependency**: `react-force-graph-2d`. Zero new backend dependencies. Everything else (layout, state, styling, data fetching, routing) is handled by the existing stack.

---

## Rendering Technology Decision: Canvas

**Chosen: HTML5 Canvas** (via react-force-graph-2d's underlying `force-graph` library)

| Approach | Practical Node Limit | Bundle Impact | Verdict |
|----------|---------------------|---------------|---------|
| **SVG** | ~500 nodes before jank | Lightest | ❌ Each node = DOM element. Reflow and repaint kill performance at the target node count. |
| **Canvas** ✅ | 1,000–10,000 smooth at 60fps | ~105KB gzipped total | ✅ Single bitmap, no DOM overhead. Sweet spot for personal inventory scale (100–3,000 nodes). |
| **WebGL** (sigma.js) | 50,000+ nodes | ~300KB+ (sigma + graphology + layout packages) | ❌ Overkill. Adds shader complexity, separate graph data model (graphology), multi-package setup for no practical benefit under 10K nodes. |
| **WebGL** (reagraph/Three.js) | 50,000+ nodes | ~600KB+ (three.js + @react-three/fiber + drei) | ❌ Absurd. Pulls in full 3D engine for a 2D graph. 20MB+ unpacked dependency tree. |

**Rationale:** A personal inventory app realistically has 100–3,000 nodes (items + categories + locations + tags). Canvas handles this at 60fps with zero optimization. WebGL's complexity tax (shader programs, separate graph data models, multi-package setups) buys nothing at this scale. SVG falls apart above a few hundred nodes.

---

## Why react-force-graph-2d

### Direct Feature Mapping to v1.1 Requirements

Every requirement maps to a built-in prop — no custom code for fundamentals:

| v1.1 Requirement | Prop/API | How |
|-------------------|----------|-----|
| Force-directed layout | Built-in d3-force | Default behavior, zero config. |
| Organic clustering (Obsidian-style) | `d3Force()` method | Tune `charge`, `link`, `center` strengths. |
| Pan & zoom | Built-in | Enabled by default. `enableZoomInteraction`, `enablePanInteraction` props. |
| Click to highlight | `onNodeClick` + `nodeColor` / `linkColor` | Track selected node in state, re-color neighbors. |
| Double-click to navigate | `onNodeClick` + timestamp diff | Detect double-click via timestamp, call `router.navigate()`. |
| Node size by connection count | `nodeVal` accessor | `nodeVal={node => node.connections}` |
| Color by entity type | `nodeColor` accessor | `nodeColor={node => typeColors[node.type]}` |
| Toggle category/location visibility | `nodeVisibility` accessor | `nodeVisibility={node => visibleTypes.has(node.type)}` |
| Items always visible | `nodeVisibility` logic | Items always return `true` in visibility accessor. |
| Edge styling by relationship type | `linkColor` + `linkWidth` accessors | Color/thickness by `link.type`. |

### Custom Node Rendering (Obsidian-like Aesthetics)

`nodeCanvasObject` gives full Canvas 2D context control for custom rendering:

```typescript
nodeCanvasObject={(node, ctx, globalScale) => {
  const fontSize = 12 / globalScale;
  const radius = Math.sqrt(node.val || 1) * 4;

  // Glow effect for highlighted nodes
  if (node.highlighted) {
    ctx.shadowColor = typeColors[node.type];
    ctx.shadowBlur = 8;
  }

  // Draw node circle
  ctx.beginPath();
  ctx.arc(node.x, node.y, radius, 0, 2 * Math.PI);
  ctx.fillStyle = typeColors[node.type];
  ctx.fill();
  ctx.shadowBlur = 0;

  // Draw label (only when zoomed in enough to read)
  if (globalScale > 0.8) {
    ctx.font = `${fontSize}px Sans-Serif`;
    ctx.textAlign = 'center';
    ctx.fillStyle = 'rgba(255, 255, 255, 0.9)';
    ctx.fillText(node.name, node.x, node.y + radius + fontSize);
  }
}}
```

### Force Tuning for Obsidian-like Feel

Access d3-force simulation directly via ref:

```typescript
const graphRef = useRef();

useEffect(() => {
  const fg = graphRef.current;
  // Stronger charge repulsion = more spacing between clusters
  fg.d3Force('charge').strength(-120).distanceMax(300);
  // Shorter link distance for parent-child = tighter grouping
  fg.d3Force('link').distance(link =>
    link.type === 'parent-child' ? 40 : 80
  );
  // Gentle centering force
  fg.d3Force('center').strength(0.05);
}, []);
```

### Highlight Pattern (click to highlight neighbors)

The library's highlight example shows the standard pattern:

```typescript
const [highlightNodes, setHighlightNodes] = useState(new Set());
const [highlightLinks, setHighlightLinks] = useState(new Set());

const handleNodeClick = (node) => {
  const neighbors = new Set();
  const links = new Set();
  graphData.links.forEach(link => {
    if (link.source.id === node.id || link.target.id === node.id) {
      neighbors.add(link.source.id);
      neighbors.add(link.target.id);
      links.add(link);
    }
  });
  neighbors.add(node.id);
  setHighlightNodes(neighbors);
  setHighlightLinks(links);
};
```

---

## Alternatives Considered

| Category | Recommended | Alternative | Why Not |
|----------|-------------|-------------|---------|
| Graph rendering | `react-force-graph-2d` | `@react-sigma/core` + `sigma` + `graphology` + `@react-sigma/layout-forceatlas2` + `graphology-layout-forceatlas2` | 5 packages vs 1. WebGL overkill for <10K nodes. ForceAtlas2 layout runs in web worker — more complex to configure. Custom node rendering requires WebGL shaders vs Canvas 2D API. Great library, wrong scale. |
| Graph rendering | `react-force-graph-2d` | `reagraph` | Pulls in Three.js + @react-three/fiber + drei — 20MB+ unpacked for a 2D graph. Dependency tree is enormous. Bundle impact catastrophic for a feature that doesn't need 3D. |
| Graph rendering | `react-force-graph-2d` | `cytoscape` + `react-cytoscapejs` | React wrapper last updated Sep 2022 — effectively abandoned. Cytoscape itself is 5.7MB unpacked, designed for bioinformatics graph analysis, not interactive visual exploration. |
| Graph rendering | `react-force-graph-2d` | Raw `d3-force` + Canvas | Maximum control but requires building ALL interaction handling (pan, zoom, drag, hit detection, click callbacks) from scratch. Weeks of work for what react-force-graph-2d provides out of the box. |
| State management | React `useState` | Zustand/Jotai | Graph data from TanStack Query. UI state (selected node, visible types, hover) is local. No new state library needed. |
| Data model | Plain `{ nodes, links }` | `graphology` | Data lives in PostgreSQL/GraphQL. Transform to flat arrays at query time. No need for a client-side graph data structure library. |

### Detailed Comparison: react-force-graph-2d vs @react-sigma/core

The only two serious contenders:

| Criterion | react-force-graph-2d | @react-sigma/core |
|-----------|---------------------|-------------------|
| **Rendering** | Canvas 2D | WebGL |
| **Physics engine** | d3-force (built-in, runs automatically) | ForceAtlas2 (separate package, web worker setup) |
| **React integration** | Single `<ForceGraph2D>` component, declarative props | Provider pattern + hooks + multiple packages |
| **Packages to install** | 1 | 5+ (`@react-sigma/core`, `sigma`, `graphology`, `@react-sigma/layout-forceatlas2`, `graphology-layout-forceatlas2`) |
| **Custom node rendering** | `nodeCanvasObject` — Canvas 2D API (familiar) | WebGL shader programs (steep learning curve) |
| **React 19 compat** | ✅ `react: "*"` | ✅ `react: "^18.0.0 \|\| ^19.0.0"` |
| **npm downloads/week** | 251K | 48K (react-sigma) / 88K (sigma) |
| **Performance ceiling** | ~10K nodes at 60fps | ~100K+ nodes at 60fps |
| **Time to first graph** | Minutes | Hours |
| **Best for** | Interactive exploration, moderate data, ship fast | Massive network analysis, 100K+ nodes |

**Verdict:** Sigma wins when you need 100K nodes or have network-science requirements. react-force-graph-2d wins for a personal inventory app with 100–3,000 nodes that needs to look good and ship in days.

---

## What NOT to Add

| Anti-Dependency | Why Tempting | Why Wrong |
|-----------------|-------------|-----------|
| **Three.js / WebGL engine** | "Future-proof for 3D" | You'll never need 3D for inventory visualization. Canvas 2D handles the node count. Three.js = 600KB+ gzipped for nothing. |
| **graphology** | "Proper graph data structure" | Data is in PostgreSQL, fetched via GraphQL. Transform to `{ nodes: [], links: [] }` at query time. A client-side graph library as intermediary adds complexity without benefit. |
| **Zustand/Jotai** | "Graph state is complex" | Graph data = TanStack Query cache. UI toggle state = React `useState`. No shared global state needed. |
| **d3 (full library)** | "More control" | react-force-graph-2d exposes d3-force via `d3Force()` ref method. Full d3 import would add ~250KB for unused modules. |
| **Web Worker for layout** | "Offload computation" | d3-force computes layout in main thread fine for <10K nodes. Workers add message-passing complexity. Only ForceAtlas2 (sigma) needs workers. |
| **react-force-graph-3d** | "3D would be cool" | Pulls in Three.js. 2D is better for information density, navigation, and performance. 3D adds visual complexity without utility for inventory exploration. |

---

## Installation

```bash
cd itemize-web

# One new dependency
pnpm add react-force-graph-2d
```

No dev dependencies. No build config changes. No Vite plugins. No backend changes.

---

## Bundle Impact Estimate

| Package | Gzipped Size (estimated) | Notes |
|---------|------------------------|-------|
| `react-force-graph-2d` | ~8KB | Thin React wrapper (react-kapsule bridge) |
| `force-graph` (transitive) | ~45KB | Core Canvas rendering + interaction engine |
| `d3-force-3d` (transitive) | ~12KB | Physics simulation (d3-force superset) |
| `d3-*` utilities (transitive) | ~25KB | d3-zoom, d3-drag, d3-selection, d3-scale |
| Other transitive deps | ~15KB | kapsule, tween.js, canvas-color-tracker, lodash-es (partial) |
| **Total added to bundle** | **~105KB gzipped** | Acceptable for a full-page feature |

For context: `recharts` (already in the project) adds ~150KB gzipped. The graph visualizer is lighter.

---

## Performance Characteristics

| Node Count | Expected FPS | Layout Settle Time | Notes |
|------------|-------------|-------------------|-------|
| 100 | 60fps | <1s | Trivial. |
| 500 | 60fps | ~1-2s | Smooth. |
| 1,000 | 60fps | ~3-5s | Good. Consider `warmupTicks` for instant display. |
| 3,000 | 50-60fps | ~5-8s | Fine. Use `warmupTicks={100}` to pre-compute layout. |
| 5,000 | 30-50fps | ~10s | Acceptable. Hide labels at low zoom. Use `autoPauseRedraw`. |
| 10,000 | 15-30fps | ~15-20s | Pushing it. Simplify node rendering, limit cooldown ticks. |

**Realistic scale for Itemize:** Even a heavy collector with 2,000 items + categories + locations + tags = ~3,000 nodes. Well within smooth performance range. No optimization needed for MVP.

### Performance Optimizations (apply later if needed)

```typescript
// Pre-compute layout before first render (avoids "settling" animation)
warmupTicks={50}

// Stop physics after layout converges (saves CPU when idle)
cooldownTicks={200}

// Auto-pause redraw when simulation stops (default — keep it)
autoPauseRedraw={true}

// Level-of-detail rendering: simplify nodes at far zoom
nodeCanvasObject={(node, ctx, globalScale) => {
  if (globalScale < 0.4) {
    // Far zoom: just dots, no labels
    ctx.beginPath();
    ctx.arc(node.x, node.y, 2, 0, 2 * Math.PI);
    ctx.fillStyle = node.color;
    ctx.fill();
    return;
  }
  // Normal rendering with labels...
}}
```

---

## Data Shape

react-force-graph-2d expects this simple format — transform from GraphQL response:

```typescript
interface GraphNode {
  id: string;
  name: string;
  type: 'item' | 'category' | 'location' | 'tag';
  val: number;      // connection count → drives node size
  color: string;    // set by entity type
  // d3-force adds x, y, vx, vy at runtime (mutable)
}

interface GraphLink {
  source: string;   // node id
  target: string;   // node id
  type: 'item-category' | 'item-location' | 'parent-child' | 'item-tag';
}

interface GraphData {
  nodes: GraphNode[];
  links: GraphLink[];
}
```

No intermediate data model needed. Query GraphQL → transform to this shape in a `useQuery` select function → pass to `<ForceGraph2D graphData={data} />`.

---

## Version Compatibility

| New Dep | Requires | Project Has | Compatible? |
|---------|----------|-------------|-------------|
| `react-force-graph-2d` ^1.29.1 | `react: "*"` | React 19.0.0 | ✅ |
| `react-force-graph-2d` ^1.29.1 | No Node.js constraint | N/A (frontend only) | ✅ |

---

## Sources

| Claim | Source | Confidence |
|-------|--------|------------|
| react-force-graph-2d v1.29.1, last release Feb 2026 | npm registry `time` field, verified | HIGH |
| react-force-graph-2d peer dep `react: "*"` | npm registry, verified | HIGH |
| 251K npm downloads/week | npm registry download API, verified | HIGH |
| Canvas rendering via force-graph, d3-force-3d physics | GitHub README + npm dependencies, verified | HIGH |
| Full API: nodeVal, nodeColor, nodeVisibility, nodeCanvasObject, onNodeClick, d3Force, zoom, zoomToFit | GitHub README (vasturiano/react-force-graph), verified | HIGH |
| @react-sigma/core v5.0.6, supports React 19 | npm registry peerDependencies, verified | HIGH |
| sigma.js uses WebGL rendering | GitHub README (jacomyal/sigma.js), verified | HIGH |
| reagraph depends on Three.js + @react-three/fiber | npm registry dependencies, verified | HIGH |
| react-cytoscapejs v2.0.0, last published Sep 2022 | npm registry time field, verified | HIGH |
| Bundle size estimates (~105KB gzipped total) | npm `dist.unpackedSize` + typical gzip ratios | MEDIUM |
| Performance characteristics (FPS by node count) | Training data + d3-force documentation notes | MEDIUM |
