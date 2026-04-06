# Feature Research: Graph Visualization for Inventory Management

**Domain:** Force-directed graph visualization for personal inventory management (Obsidian-style)
**Researched:** 2025-07-14
**Confidence:** HIGH

## Reference Analysis

Findings below are synthesized from analysis of graph visualization patterns in: Obsidian (primary inspiration), TheBrain, Roam Research, Logseq, Neo4j Bloom, and Cytoscape-based tools. Confidence is HIGH — these are well-established interaction patterns with years of user feedback across multiple products.

### How Obsidian's Graph View Works

Obsidian's global graph is the reference model. Key behaviors:

- **Force-directed physics simulation** with configurable forces (center force, repel strength, link distance, link force). Nodes settle into organic clusters based on connectivity.
- **Node size scales with backlink count** — highly connected notes appear larger, creating a visual hierarchy without manual layout.
- **Color coding by group** — configurable via CSS queries (tag, folder, filename pattern). Each group gets a distinct color.
- **Hover → highlight neighborhood** — hovering a node dims all unrelated nodes/edges, leaving only the hovered node and its direct connections visible. This is the single most important interaction.
- **Click → navigate** to the note. No intermediate detail panel in the graph view.
- **Drag nodes** to manually reposition. Pinning is implicit (dragged nodes stay put until graph resets).
- **Zoom + pan** — mousewheel zoom, click-drag pan, standard infinite canvas controls.
- **Filter controls** in a side panel: search bar, tag filters, path filters, toggle orphan nodes, toggle arrows, adjust force parameters.
- **No edge labels or edge type differentiation** — all links look the same. This is a known weakness.
- **Local graph** — sidebar panel showing only the current note and 1-2 hops of neighbors. Extremely useful for focused exploration.

### How TheBrain Differs

TheBrain uses a **focused navigation model** rather than a global overview:
- Always centered on one "active thought" with connections radiating out
- **Typed relationships:** parent (above), child (below), jump (lateral/associative)
- Smooth fly-through animation when clicking to navigate
- Breadcrumb history trail of navigation path
- Detail panel shows properties of the active node without leaving the graph

### What Inventory Context Changes

Itemize's graph differs from knowledge graphs in important ways:

1. **Structured relationships** — Item→Category, Item→Location, Parent→Child, Item→Tag are defined types, not freeform links. This is an advantage: edges can be visually differentiated.
2. **Hub-and-spoke topology** — Categories and locations are natural hubs with many item spokes. The graph will form clusters around categories/locations, not evenly distributed.
3. **Smaller scale** — Personal inventory is typically 50-500 items, 5-50 categories, 5-20 locations. This is 10-100x smaller than typical Obsidian vaults. Performance is not a concern.
4. **Entity types are distinct** — Items, categories, locations, and tags are semantically different. Color-coding by type (not arbitrary groups) is natural and obvious.
5. **Dual navigation value** — Graph helps discover "which items share a location?" or "which categories overlap via shared items?" — questions that list views can't answer quickly.

## Feature Landscape

### Table Stakes (Users Expect These)

Features that any graph visualization must have. Omitting these makes the feature feel broken or unfinished. These patterns are universal across Obsidian, TheBrain, Logseq, Roam, and every force-directed graph tool.

| Feature | Why Expected | Complexity | Dependencies |
|---------|--------------|------------|-------|
| **Force-directed layout** | The defining visual pattern. Organic clustering by connectivity. Users who see "graph view" expect physics simulation, not a static diagram. | MEDIUM | Graph library (d3-force, @react-force-graph, etc.) |
| **Zoom & pan** | Mandatory for any canvas/graph. Users need to explore dense areas and see the full picture. Mousewheel zoom + drag pan. | LOW | Built into any graph library |
| **Color-coded nodes by entity type** | Items, categories, locations, tags must be visually distinguishable at a glance. Every graph tool does this. | LOW | Entity type mapping → color palette; existing color constants in app |
| **Node size scales with connection count** | Highly connected nodes (categories with many items, locations with many items) should be visually prominent. Universal pattern from Obsidian onward. | LOW | Count edges per node, map to radius range |
| **Hover → highlight neighborhood** | The most important interaction. Hovering a node dims everything except the node and its directly connected neighbors + edges. Without this, dense graphs are unreadable. | MEDIUM | Per-node opacity/filter toggling on hover state |
| **Click → highlight + select** | Clicking selects a node, persisting the highlight until clicking elsewhere. Shows what's connected. | LOW | Selection state management |
| **Double-click → navigate to entity detail** | Users need to go from graph discovery to entity detail pages. Double-click is the standard pattern (Obsidian uses single-click; TheBrain uses single-click). | LOW | TanStack Router `navigate()` to existing `/items/$id`, `/categories/$id`, `/locations/$id` routes |
| **Node labels** | Names must be visible on or near nodes. Without labels, the graph is meaningless. Truncation for long names. | LOW | Text rendering on/near nodes; CSS truncation |
| **Legend / color key** | Users need to know what each color represents (Item vs Category vs Location vs Tag). | LOW | Static UI component showing type→color mapping |
| **Loading state** | Graph data takes time to fetch and physics takes time to settle. Need a loading indicator. | LOW | Standard loading pattern from existing hooks |
| **Responsive canvas** | Graph must fill available space and resize with the viewport. | LOW | ResizeObserver or container query |

### Differentiators (Competitive Advantage)

Features that make Itemize's graph view uniquely valuable for inventory context, not just a generic graph.

| Feature | Value Proposition | Complexity | Dependencies |
|---------|-------------------|------------|-------|
| **Toggle category/location/tag node visibility** | Let users focus on just items + their hierarchy, or add category hubs, or see spatial (location) clusters. This is the primary control panel. Obsidian has tag/path filters but not type toggles because all its nodes are the same type. Itemize's typed entities make this natural. | MEDIUM | Filter state in React; re-computing visible graph subset; existing workspace data hooks for categories/locations |
| **Edge type differentiation** | Different colors or dash patterns for Item→Category, Item→Location, Parent→Child, Item→Tag edges. Obsidian's biggest weakness is that all edges look identical. Inventory has clear relationship types — exploit this. | MEDIUM | Edge styling per relationship type |
| **Drag nodes to reposition** | Users want to untangle clusters or arrange nodes manually. Standard in Obsidian and TheBrain. | LOW | Built into most graph libraries (d3-force supports drag) |
| **Node tooltips on hover** | Show entity name, type, and connection count on hover — quick info without navigating away. More than Obsidian (which shows just the filename), less than a full detail panel. | LOW | Tooltip component (existing Radix tooltip in app) |
| **Search → highlight on graph** | Type a name to find and highlight a node in the graph. Obsidian has this. Critical for inventories with 100+ items. | MEDIUM | Search input + node matching + camera animation to center on match |
| **Entity thumbnail in nodes** | Show item/category/location images (already stored via entity images system) as node backgrounds or insets. No knowledge tool does this because notes don't have images. Inventory items do. Unique and high-value. | MEDIUM | Existing `primaryImage.thumbnailUrl` data; circular clip masking in canvas/SVG |
| **Sidebar detail panel on select** | When a node is selected, show a slide-out panel with entity details (name, description, image, connections list) without navigating away. TheBrain does this well. Lets users browse the graph without losing context. | MEDIUM-HIGH | New sidebar component; data fetching per selected entity; existing entity detail patterns |

### Anti-Features (Commonly Requested, Often Problematic)

Features that seem valuable but create significant complexity for marginal benefit in an inventory context.

| Feature | Why Requested | Why Problematic | Alternative |
|---------|---------------|-----------------|-------------|
| **3D graph visualization** | Looks impressive in demos | Terrible UX: occlusion problems, disorienting rotation, mobile unusable, accessibility nightmare, 3x rendering complexity. Every 3D graph experiment in production tools has been abandoned or sidelined. | 2D force-directed is the proven standard. Depth is conveyed via node size and opacity. |
| **Graph editing (create relationships from graph)** | "Drag to connect items" feels natural | Duplicates existing CRUD UX, creates conflicting edit paths, requires undo/redo system for graph mutations, edge cases with validation (can't assign two categories). Graph is for discovery, not editing. | Double-click navigates to detail page where relationships are edited via existing forms. |
| **Multiple layout algorithms** | "What about hierarchical? Radial? Circular?" | Inventory data doesn't benefit from alternative layouts. Force-directed with hub-and-spoke topology naturally produces the most useful structure. Additional layouts add UI complexity for zero insight gain. | Force-directed only. Tree layout could be a v2 consideration for parent-child hierarchy specifically. |
| **Real-time graph updates** | "Graph should update when items change" | Adds WebSocket/subscription complexity. Personal inventory changes slowly — reloading the graph page gives fresh data. Live updates create jarring node/edge additions that disrupt spatial memory. | Refetch on page focus or manual refresh button. TanStack Query stale-while-revalidate handles this. |
| **Advanced graph analytics** | "Show betweenness centrality, PageRank, community detection" | Over-engineering for personal inventory. Users want to see what's connected to what, not compute graph metrics. Analytics add CPU cost and UX complexity (what does "betweenness" even mean for a toolbox?). | Connection count on nodes is the only metric that matters. |
| **Full-text graph search with regex** | Power users ask for regex/advanced search | Inventory names are short and distinctive. Simple substring match is sufficient. Regex adds complexity for 0.1% of users. | Simple case-insensitive substring search on node names. |
| **Configurable force parameters UI** | Obsidian exposes repel strength, link distance, etc. | Obsidian needs this because vaults vary wildly in size/density. Inventory graphs are small and consistent. Default parameters will work. Exposing physics knobs confuses non-technical users. | Tune defaults once during development. No user-facing controls. |
| **Minimap** | Common in large canvas tools | Inventory graphs are small enough (50-500 nodes) to fit in viewport with moderate zoom. Minimap adds permanent UI clutter for a rarely-needed navigation aid. | Fit-to-screen button (reset zoom/pan to show all nodes). |
| **Export graph as image/SVG** | "I want to share my graph" | Niche use case, adds file generation complexity. Screenshots exist. | Defer indefinitely. If ever needed, browser screenshot APIs or html2canvas. |

## Feature Dependencies

```
[Graph Data Query] (new GraphQL endpoint)
    └──requires──> [Existing item/category/location/tag workspace queries]

[Force-directed Layout]
    └──requires──> [Graph Data Query]
    └──requires──> [Graph rendering library]

[Color-coded Nodes]
    └──requires──> [Force-directed Layout]

[Node Size Scaling]
    └──requires──> [Force-directed Layout]
    └──requires──> [Edge/connection count per node]

[Hover Highlight]
    └──requires──> [Force-directed Layout]

[Click Select + Double-click Navigate]
    └──requires──> [Force-directed Layout]
    └──requires──> [TanStack Router navigation (existing)]

[Toggle Category/Location/Tag Visibility]
    └──requires──> [Force-directed Layout]
    └──requires──> [Graph Data Query] (data already fetched, just filtered client-side)

[Edge Type Differentiation]
    └──requires──> [Force-directed Layout]
    └──requires──> [Relationship type metadata on edges]

[Search → Highlight]
    └──requires──> [Force-directed Layout]
    └──requires──> [Node label index]

[Entity Thumbnails in Nodes]
    └──requires──> [Force-directed Layout]
    └──requires──> [Entity images system (existing v1.0)]

[Sidebar Detail Panel]
    └──requires──> [Click Select]
    └──requires──> [Entity detail data fetching (existing hooks)]

[Drag Nodes]
    └──requires──> [Force-directed Layout] (built-in to most graph libs)
```

### Dependency Notes

- **Graph Data Query** is the foundation — need a single GraphQL query that returns all nodes and edges for a workspace. Existing hooks fetch items/categories/locations/tags separately; the graph needs either a combined query or client-side assembly from existing hooks.
- **Entity thumbnails** have zero new backend work — entity images with `thumbnailUrl` already exist from v1.0. Just need to include them in graph node data.
- **Toggle controls** are pure client-side filtering — all data is loaded, visibility is toggled in the graph component state.
- **Sidebar detail panel** can reuse existing entity detail data fetching hooks (`useItemById`, `useCategoryById`, `useLocationById`).

## MVP Definition

### Launch With (v1.1 Core)

Minimum viable graph that delivers the "see your inventory's hidden structure" value proposition.

- [ ] **Force-directed layout page** — new route `/graph`, sidebar nav entry with graph icon
- [ ] **All items as nodes** — always visible, colored distinctly
- [ ] **Category nodes (toggleable)** — shown by default, can hide
- [ ] **Location nodes (toggleable)** — shown by default, can hide
- [ ] **All edge types rendered** — Item→Category, Item→Location, Parent→Child, Item→Tag
- [ ] **Node size scales with connection count** — more connections = larger node
- [ ] **Color-coded by entity type** — 4 colors: item, category, location, tag
- [ ] **Hover highlight** — dim non-neighbors, highlight connected nodes + edges
- [ ] **Click to select + persistent highlight** — clicking locks the highlight state
- [ ] **Double-click to navigate** — opens entity detail page
- [ ] **Node labels** — entity names, truncated if long
- [ ] **Zoom & pan** — standard canvas controls
- [ ] **Legend** — color key showing type mapping
- [ ] **Toggle controls panel** — checkboxes for category/location/tag visibility
- [ ] **Edge type differentiation** — different colors or styles per relationship type

### Add After Validation (v1.1.x)

Features to add once core graph is working and users are engaging with it.

- [ ] **Search → highlight** — text input that finds and centers on a node. Trigger: users with 100+ items struggle to find specific nodes.
- [ ] **Entity thumbnail in item nodes** — show item images. Trigger: graph looks too abstract, users want visual recognition.
- [ ] **Drag nodes** — manual repositioning. Trigger: clusters overlap and users want to untangle.
- [ ] **Fit-to-screen button** — reset zoom/pan to show all nodes. Trigger: users get lost navigating.

### Future Consideration (v1.2+)

- [ ] **Sidebar detail panel on select** — slide-out with entity details. Defer because: significant UI work, and double-click-to-navigate covers the use case.
- [ ] **Local graph mode** — show only selected node + N-hop neighbors (Obsidian-style). Defer because: requires mode switching UI and separate layout logic.
- [ ] **Tag nodes as a toggleable type** — tags as visual nodes (not just edges). Defer because: adds visual noise; tags already manifest as edges on items.
- [ ] **Filter by specific category/location** — show only items in one category. Defer because: toggle controls cover the 80% case.
- [ ] **Animated physics settling** — visible simulation running (nodes bouncing, settling). Defer because: looks nice but requires WebGL for smooth animation at scale; start with pre-computed layout.

## Feature Prioritization Matrix

| Feature | User Value | Implementation Cost | Priority |
|---------|------------|---------------------|----------|
| Force-directed layout | HIGH | MEDIUM | **P1** |
| Color-coded nodes | HIGH | LOW | **P1** |
| Node size scaling | HIGH | LOW | **P1** |
| Hover highlight neighborhood | HIGH | MEDIUM | **P1** |
| Click select + double-click navigate | HIGH | LOW | **P1** |
| Toggle category/location visibility | HIGH | MEDIUM | **P1** |
| Edge type differentiation | MEDIUM | MEDIUM | **P1** |
| Node labels | HIGH | LOW | **P1** |
| Zoom & pan | HIGH | LOW | **P1** |
| Legend / color key | MEDIUM | LOW | **P1** |
| Drag nodes | MEDIUM | LOW | **P2** |
| Search → highlight on graph | MEDIUM | MEDIUM | **P2** |
| Entity thumbnails in nodes | MEDIUM | MEDIUM | **P2** |
| Fit-to-screen button | LOW | LOW | **P2** |
| Sidebar detail panel | MEDIUM | HIGH | **P3** |
| Local graph mode | MEDIUM | HIGH | **P3** |
| Configurable force parameters | LOW | MEDIUM | **P3** |
| Tag nodes (not just edges) | LOW | MEDIUM | **P3** |

**Priority key:**
- P1: Must have for launch — the graph is incomplete without these
- P2: Should have, add once core is working — polish and discoverability
- P3: Nice to have, future consideration — significant effort, deferred value

## Competitor Feature Analysis

| Feature | Obsidian | TheBrain | Logseq | Itemize Approach |
|---------|----------|----------|--------|-----------------|
| Layout | Force-directed, configurable forces | Focused plex (one active node) | Force-directed, simpler | Force-directed, fixed defaults optimized for inventory topology |
| Node types | Single type (notes) | Single type (thoughts) | Single type (pages) | **Multiple types** (item/category/location/tag) — unique advantage |
| Edge types | Single type (link) | Three types (parent/child/jump) | Single type (link) | **Four types** (category/location/parent/tag) — unique advantage |
| Color coding | By tag/path groups (manual config) | By type (parent/child/jump) | By namespace | By entity type (automatic, zero config) |
| Size scaling | By link count | Fixed size | By link count | By connection count |
| Hover interaction | Highlight + dim | Highlight + animate connections | Highlight + dim | Highlight + dim (Obsidian pattern) |
| Navigation | Single-click → open note | Single-click → navigate (fly-through) | Single-click → open page | Click → select/highlight, double-click → navigate |
| Filtering | Tag/path/search | Type filter | Page filter | **Entity type toggles** + search |
| Node images | No | No | No | **Yes** — entity thumbnails (unique differentiator) |
| Detail panel | No (navigates away) | Yes (sidebar properties) | No | Future (v1.2+) |
| Local graph | Yes (sidebar, 1-2 hops) | Core concept (always focused) | No | Future (v1.2+) |
| Scale target | 1K-50K nodes | 1K-100K nodes | 1K-10K nodes | 50-1K nodes (personal inventory) |

## Data Model → Graph Mapping

The existing schema maps cleanly to graph nodes and edges:

### Nodes

| Entity | Source Table | Already Queried? | Key Fields for Graph |
|--------|-------------|------------------|---------------------|
| Item | `items` | ✅ `useItemsByWorkspace` | id, name, asset (image), categoryId, locationId, parentId |
| Category | `categories` | ✅ `useCategoriesByWorkspace` | id, name, asset (image) |
| Location | `locations` | ✅ `useLocationsByWorkspace` | id, name, asset (image) |
| Tag | `tags` | ✅ `useTagsByWorkspace` | id, name, color |

### Edges (derived from existing relationships)

| Edge Type | Source | How Derived | Visual Style Suggestion |
|-----------|--------|-------------|------------------------|
| Item → Category | `items.categoryId` | Existing on item query response (`item.category.id`) | Solid line, category color |
| Item → Location | `items.locationId` | Existing on item query response (`item.location.id`) | Dashed line, location color |
| Parent → Child | `items.parentId` | Existing on item query response (`item.parent.id`) | Thick solid line, hierarchy color |
| Item → Tag | `tagInstances` | Existing on item query response (`item.tags[].id`) | Dotted line, tag's own color |

**Key insight:** All relationship data needed for the graph is already available in the existing `useItemsByWorkspace` query response. Items include `category { id }`, `location { id }`, `parent { id }`, and `tags { id, name, color }`. No new backend endpoint is strictly required for v1 — the graph can be assembled client-side from existing workspace data hooks.

### Potential Optimized Backend Query (v1.1.x)

If client-side assembly is too chatty or slow, a dedicated `graphData(workspaceId: ID!)` query could return a pre-assembled node/edge structure. But with <1,000 entities in a personal inventory, the existing hooks should suffice.

## Existing Infrastructure Leverage

| Existing | How Graph Uses It |
|----------|-------------------|
| `useItemsByWorkspace` hook | Fetches all items with category/location/parent/tag refs |
| `useCategoriesByWorkspace` hook | Fetches all categories (for category nodes) |
| `useLocationsByWorkspace` hook | Fetches all locations (for location nodes) |
| `useTagsByWorkspace` hook | Fetches all tags (for tag edge/node data) |
| TanStack Router | `navigate()` for double-click → entity detail |
| TanStack Query | Caching, stale-while-revalidate for graph data |
| Radix UI Tooltip | Node hover tooltips |
| Radix UI Toggle Group | Toggle category/location/tag visibility |
| Existing color system (`src/constants/colors.ts`) | Base palette for node type colors |
| Entity images (`thumbnailUrl`) | Item thumbnails in nodes (P2) |
| Sidebar layout (`_app/_layout/route.tsx`) | Graph page sits within existing layout shell |

## Sources

- Obsidian Graph View — analyzed feature set, interaction patterns, and known limitations. Confidence: HIGH (well-documented, widely discussed in community).
- TheBrain — analyzed focused navigation model and typed relationship visualization. Confidence: HIGH (established product with 20+ year history).
- Roam Research, Logseq — analyzed as secondary references for graph interaction patterns. Confidence: HIGH.
- Neo4j Bloom — analyzed for typed-graph visualization patterns (expand/collapse, property-based styling). Confidence: HIGH.
- D3-force, @react-force-graph ecosystem — analyzed for implementation feasibility. Confidence: MEDIUM (specific library choice deferred to STACK.md).
- Itemize existing codebase — verified data model, existing hooks, GraphQL schema, and route patterns. Confidence: HIGH (direct code analysis).

---
*Feature research for: Graph visualization in inventory management (v1.1 milestone)*
*Researched: 2025-07-14*
*Confidence: HIGH — patterns well-established across multiple production tools; inventory-specific adaptations are straightforward*
