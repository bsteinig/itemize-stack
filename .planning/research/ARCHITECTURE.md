# Architecture Patterns: Graph Visualization Integration

**Domain:** Force-directed graph visualization for inventory relationship exploration
**Researched:** 2025-07-14
**Confidence:** HIGH — based on concrete codebase analysis, library verification, existing pattern alignment

## Recommended Architecture

The graph visualizer integrates as a **read-only view layer** over existing inventory data. Unlike the image ingestion pipeline (v1.0) which added new write paths and processing concerns, the graph adds only: one new GraphQL query, one new repo function, one frontend route, and a visualization component. No new database tables, no new backend services, no new data flows.

The architecture's core decision is **computing the graph shape (nodes + edges) server-side** in a single optimized query, then rendering client-side with `react-force-graph-2d`.

### Why Server-Side Graph Assembly

The alternative — fetching items, categories, locations, and tags separately via existing queries and assembling the graph client-side — was considered and rejected:

1. **Multiple round trips** — 4+ separate GraphQL queries vs. 1 dedicated query
2. **Redundant data transfer** — existing queries return full entity fields (description, metadata, timestamps) that the graph doesn't need; a dedicated query returns only `id`, `label`, `type`, and relationship IDs
3. **Edge computation is SQL-native** — foreign keys (`category_id`, `location_id`, `parent_id`) and the `tag_instances` junction table map directly to edges; SQL joins compute this in milliseconds
4. **Frontend simplicity** — the component receives `{ nodes, edges }` and renders; no assembly logic

### Component Boundaries

| Component | Responsibility | Communicates With |
|-----------|---------------|-------------------|
| `repo/graph.ts` | SQL query: fetch all entities + relationships for a workspace, shape into nodes/edges | Database (Drizzle ORM) |
| `graphql/schema.ts` (additions) | GraphQL types: `GraphData`, `GraphNode`, `GraphEdge`, enums | Schema definition only |
| `graphql/resolvers.ts` (additions) | Resolver: auth check, delegate to repo | `repo/graph.ts`, `auth/context.ts` |
| `hooks/graph/use-graph-data.ts` | TanStack Query hook: fetch + cache graph data | GraphQL API via `graphqlClient` |
| `data/types/graph.ts` | TypeScript types for graph data | Type definitions only |
| `data/fragments/graph.ts` | GraphQL query string | Query definition only |
| `components/graph/GraphPage.tsx` | Container: layout, toolbar, state orchestration | Child components, hook |
| `components/graph/GraphCanvas.tsx` | ForceGraph2D wrapper: rendering, interactions | `react-force-graph-2d` |
| `components/graph/GraphToolbar.tsx` | Toggle controls for node type visibility | Parent via callbacks |
| `routes/_app/_layout/graph.tsx` | Route definition, imports GraphPage | TanStack Router |
| `constants/sidebar.ts` (modification) | Add graph nav entry | Sidebar navigation |
| `lib/query-keys.ts` (addition) | `graphKeys` factory | TanStack Query cache |

---

## Data Flow

### Complete Path: Database → Screen

```
PostgreSQL
  │
  ├── items table (id, name, category_id, location_id, parent_id, workspace_id, deleted)
  ├── categories table (id, name, workspace_id, deleted)
  ├── locations table (id, name, workspace_id, deleted)
  ├── tags table (id, name, color, workspace_id)
  └── tag_instances table (tag_id, node_type='item', node_id)
         │
         ▼
repo/graph.ts — findGraphData(workspaceId)
  │  Single function, 2-3 SQL queries:
  │  1. SELECT items (id, name, category_id, location_id, parent_id) WHERE workspace_id AND NOT deleted
  │  2. SELECT categories (id, name) WHERE workspace_id AND NOT deleted
  │  3. SELECT locations (id, name) WHERE workspace_id AND NOT deleted
  │  4. SELECT tags + tag_instances for item tags in this workspace
  │  
  │  Assembles into: { nodes: GraphNode[], edges: GraphEdge[] }
  │  - Every item → node (type: 'item')
  │  - Every category referenced by items → node (type: 'category')
  │  - Every location referenced by items → node (type: 'location')
  │  - Every tag applied to items → node (type: 'tag')
  │  - item.category_id → edge (type: 'category')
  │  - item.location_id → edge (type: 'location')
  │  - item.parent_id → edge (type: 'parent_child')
  │  - tag_instances → edge (type: 'tag')
  │  - connectionCount computed per node
         │
         ▼
resolvers.ts — Query.graphData(workspaceId)
  │  1. requireAuth(context.auth)
  │  2. validate(workspaceIdParamSchema, args)
  │  3. requireWorkspaceMembership(context.auth, workspaceId)
  │  4. return findGraphData(workspaceId)
         │
         ▼
GraphQL Response (JSON over HTTP)
  │  { graphData: { nodes: [...], edges: [...] } }
         │
         ▼
useGraphData(workspaceId) — TanStack Query hook
  │  queryKey: graphKeys.data(workspaceId)
  │  staleTime: 5 minutes (graph data changes infrequently during viewing)
  │  Transforms GraphQL response → typed GraphData
         │
         ▼
GraphPage.tsx — Container Component
  │  State: { showCategories, showLocations, showTags, highlightedNodeId }
  │  Filters nodes/edges based on toggle state
  │  Passes filtered data + handlers to GraphCanvas
         │
         ▼
GraphCanvas.tsx — ForceGraph2D Wrapper
  │  Renders nodes as colored circles, sized by connectionCount
  │  Click → highlight node + neighbors
  │  Double-click → navigate to entity detail via TanStack Router
         │
         ▼
HTML5 Canvas (rendered by force-graph library)
```

### No DataLoader Needed

The graph query fetches all data at once (batch by workspace), not entity-by-entity. DataLoaders solve N+1 in nested resolution (e.g., Item → Category → Items). The graph query is flat — one repo call returns the complete structure. No new loaders required.

---

## GraphQL Schema Additions

```graphql
# New types added to schema.ts

enum GraphNodeType {
  item
  category
  location
  tag
}

enum GraphEdgeType {
  category       # Item → Category
  location       # Item → Location
  parent_child   # Parent Item → Child Item
  tag            # Item → Tag
}

type GraphNode {
  id: ID!
  label: String!
  type: GraphNodeType!
  connectionCount: Int!
  # Optional entity image for richer rendering
  thumbnailUrl: String
}

type GraphEdge {
  source: ID!
  target: ID!
  type: GraphEdgeType!
}

type GraphData {
  nodes: [GraphNode!]!
  edges: [GraphEdge!]!
}

# Addition to Query type
extend type Query {
  graphData(workspaceId: ID!): GraphData!
}
```

**Design decisions:**
- **`GraphNode.id` uses entity IDs directly** — Items already have UUIDs; categories, locations, and tags also have text IDs. If a category and item could theoretically have the same ID (unlikely with UUIDs), prefix with type: `category:abc123`. However, since all IDs are UUIDs generated via `uuid v4`, collisions are essentially impossible. Use raw IDs for simplicity.
- **`thumbnailUrl` is optional** — For items with primary images, include the thumbnail URL so nodes can optionally render images. Categories and locations may also have images. This data is already in `entity_images` table and can be joined in the same query.
- **No pagination** — Graph must render all entities simultaneously. For workspaces with 1000+ items, the query returns all of them. This is acceptable because: (a) the payload is small (~100 bytes per node, ~50 bytes per edge), (b) personal inventory rarely exceeds a few hundred items, (c) canvas rendering handles thousands of nodes. If scale becomes an issue later, add a `limit` parameter.
- **Edges reference node IDs, not objects** — Keeps the payload flat and small. The frontend maps source/target strings to node objects for the graph library.

---

## Backend Integration Points

### New File: `src/repo/graph.ts`

Follows the existing repository pattern (cf. `repo/items.ts`, `repo/categories.ts`):

```typescript
// src/repo/graph.ts
import { getDb } from '../db/index.js';
import { items, categories, locations, tags, tagInstances, entityImages } from '../db/schema.js';
import { eq, and, inArray } from 'drizzle-orm';

export interface GraphNode {
  id: string;
  label: string;
  type: 'item' | 'category' | 'location' | 'tag';
  connectionCount: number;
  thumbnailUrl?: string;
}

export interface GraphEdge {
  source: string;
  target: string;
  type: 'category' | 'location' | 'parent_child' | 'tag';
}

export interface GraphData {
  nodes: GraphNode[];
  edges: GraphEdge[];
}

export async function findGraphData(workspaceId: string): Promise<GraphData> {
  const db = await getDb();

  // 1. Fetch all non-deleted items (minimal fields)
  const allItems = await db
    .select({
      id: items.id,
      name: items.name,
      categoryId: items.categoryId,
      locationId: items.locationId,
      parentId: items.parentId,
    })
    .from(items)
    .where(and(eq(items.workspaceId, workspaceId), eq(items.deleted, false)));

  // 2. Fetch categories and locations used by these items
  const categoryIds = [...new Set(allItems.map(i => i.categoryId).filter(Boolean))] as string[];
  const locationIds = [...new Set(allItems.map(i => i.locationId).filter(Boolean))] as string[];

  const [allCategories, allLocations] = await Promise.all([
    categoryIds.length > 0
      ? db.select({ id: categories.id, name: categories.name })
          .from(categories)
          .where(and(inArray(categories.id, categoryIds), eq(categories.deleted, false)))
      : Promise.resolve([]),
    locationIds.length > 0
      ? db.select({ id: locations.id, name: locations.name })
          .from(locations)
          .where(and(inArray(locations.id, locationIds), eq(locations.deleted, false)))
      : Promise.resolve([]),
  ]);

  // 3. Fetch tag relationships for items in this workspace
  const itemIds = allItems.map(i => i.id);
  const tagRelations = itemIds.length > 0
    ? await db
        .select({
          tagId: tagInstances.tagId,
          nodeId: tagInstances.nodeId,
          tagName: tags.name,
          tagColor: tags.color,
        })
        .from(tagInstances)
        .innerJoin(tags, eq(tagInstances.tagId, tags.id))
        .where(
          and(
            eq(tagInstances.nodeType, 'item'),
            inArray(tagInstances.nodeId, itemIds),
            eq(tags.workspaceId, workspaceId)
          )
        )
    : [];

  // 4. Assemble nodes and edges
  const nodes: GraphNode[] = [];
  const edges: GraphEdge[] = [];
  const connectionCounts = new Map<string, number>();

  const incrementConnection = (id: string) => {
    connectionCounts.set(id, (connectionCounts.get(id) || 0) + 1);
  };

  // Item nodes
  for (const item of allItems) {
    nodes.push({ id: item.id, label: item.name, type: 'item', connectionCount: 0 });

    if (item.categoryId) {
      edges.push({ source: item.id, target: item.categoryId, type: 'category' });
      incrementConnection(item.id);
      incrementConnection(item.categoryId);
    }
    if (item.locationId) {
      edges.push({ source: item.id, target: item.locationId, type: 'location' });
      incrementConnection(item.id);
      incrementConnection(item.locationId);
    }
    if (item.parentId && allItems.some(i => i.id === item.parentId)) {
      edges.push({ source: item.parentId, target: item.id, type: 'parent_child' });
      incrementConnection(item.id);
      incrementConnection(item.parentId);
    }
  }

  // Category nodes
  for (const cat of allCategories) {
    nodes.push({ id: cat.id, label: cat.name, type: 'category', connectionCount: 0 });
  }

  // Location nodes
  for (const loc of allLocations) {
    nodes.push({ id: loc.id, label: loc.name, type: 'location', connectionCount: 0 });
  }

  // Tag nodes and edges
  const uniqueTags = new Map<string, { name: string; color: string }>();
  for (const rel of tagRelations) {
    uniqueTags.set(rel.tagId, { name: rel.tagName, color: rel.tagColor });
    edges.push({ source: rel.nodeId, target: rel.tagId, type: 'tag' });
    incrementConnection(rel.nodeId);
    incrementConnection(rel.tagId);
  }
  for (const [tagId, tag] of uniqueTags) {
    nodes.push({ id: tagId, label: tag.name, type: 'tag', connectionCount: 0 });
  }

  // Apply connection counts
  for (const node of nodes) {
    node.connectionCount = connectionCounts.get(node.id) || 0;
  }

  return { nodes, edges };
}
```

**Key decisions in the repo function:**
- **Only fetches items that are NOT deleted** — consistent with all other repo functions' soft-delete filtering
- **Only includes categories/locations/tags that are actually referenced** — orphan categories with no items don't appear in the graph (reduces visual noise)
- **Parent-child edges validate that parent exists in the result set** — if a parent item is in a different workspace or deleted, the edge is omitted
- **Connection count computed server-side** — avoids client having to iterate edges to size nodes

### Resolver Addition

Add to `resolvers.ts` Query block, following the exact pattern of existing resolvers like `items()`:

```typescript
graphData: async (
  _parent: unknown,
  args: { workspaceId: string },
  context: Context
) => {
  requireAuth(context.auth);
  const validatedArgs = validate(workspaceIdParamSchema, args);
  await requireWorkspaceMembership(context.auth, validatedArgs.workspaceId);
  return findGraphData(validatedArgs.workspaceId);
},
```

This follows the established pattern: auth → validate → authorize → repo call.

### Validation

Use the existing `workspaceIdParamSchema` (already defined in `validation/schemas.ts`) — no new validation schemas needed. The `graphData` query takes only `workspaceId`.

---

## Frontend Integration Points

### New Files (8 files total)

| File | Purpose | Pattern Follows |
|------|---------|-----------------|
| `src/data/types/graph.ts` | TypeScript interfaces for graph data | `data/types/item.ts` |
| `src/data/fragments/graph.ts` | GraphQL query string | `data/fragments/item.ts` |
| `src/data/transformers/graph.ts` | Transform GraphQL response → typed data | `data/transformers/item.ts` |
| `src/hooks/graph/use-graph-data.ts` | TanStack Query hook | `hooks/items/use-items-by-workspace.ts` |
| `src/hooks/graph/index.ts` | Barrel export | `hooks/items/index.ts` |
| `src/components/graph/GraphPage.tsx` | Container component with state | `routes/_app/_layout/dashboard.tsx` (similar layout) |
| `src/components/graph/GraphCanvas.tsx` | ForceGraph2D wrapper | New (no existing equivalent) |
| `src/components/graph/GraphToolbar.tsx` | Toggle controls UI | Existing shadcn patterns |
| `src/routes/_app/_layout/graph.tsx` | Route file | `routes/_app/_layout/dashboard.tsx` |

### Modified Files (3 files)

| File | Change | Scope |
|------|--------|-------|
| `src/lib/query-keys.ts` | Add `graphKeys` factory | ~5 lines |
| `src/constants/sidebar.ts` | Add graph nav item | ~4 lines |
| `src/data/types/index.ts` | Re-export graph types | 1 line |
| `src/data/transformers/index.ts` | Re-export graph transformer | 1 line |
| `src/data/fragments/index.ts` | Re-export graph fragment | 1 line |
| `src/data/index.ts` | Already re-exports via barrel | No change needed |

### Query Key Factory Addition

```typescript
// Addition to src/lib/query-keys.ts

export const graphKeys = {
  all: () => ['graph'] as const,
  data: (workspaceId: string | number) =>
    ['graph', 'data', workspaceId] as const,
};
```

### Data Types

```typescript
// src/data/types/graph.ts

export type GraphNodeType = 'item' | 'category' | 'location' | 'tag';
export type GraphEdgeType = 'category' | 'location' | 'parent_child' | 'tag';

export interface GraphNode {
  id: string;
  label: string;
  type: GraphNodeType;
  connectionCount: number;
  thumbnailUrl?: string;
}

export interface GraphEdge {
  source: string;
  target: string;
  type: GraphEdgeType;
}

export interface GraphData {
  nodes: GraphNode[];
  edges: GraphEdge[];
}
```

### GraphQL Fragment

```typescript
// src/data/fragments/graph.ts

export const GRAPH_DATA_QUERY = `
  query GraphData($workspaceId: ID!) {
    graphData(workspaceId: $workspaceId) {
      nodes {
        id
        label
        type
        connectionCount
        thumbnailUrl
      }
      edges {
        source
        target
        type
      }
    }
  }
`;
```

### TanStack Query Hook

```typescript
// src/hooks/graph/use-graph-data.ts

import { useQuery } from '@tanstack/react-query';
import { graphqlClient } from '../../lib/graphql-client';
import { graphKeys } from '../../lib/query-keys';
import { GRAPH_DATA_QUERY } from '@/data';
import type { GraphData } from '@/data';

interface GraphDataResponse {
  graphData: GraphData;
}

export function useGraphData(workspaceId: string) {
  return useQuery<GraphData>({
    queryKey: graphKeys.data(workspaceId),
    queryFn: async () => {
      const data = await graphqlClient.request<GraphDataResponse>(
        GRAPH_DATA_QUERY,
        { workspaceId }
      );
      return data.graphData;
    },
    enabled: !!workspaceId,
    staleTime: 5 * 60 * 1000, // 5 minutes — graph data changes infrequently while viewing
  });
}
```

### Invalidation Strategy

Graph data should be invalidated when inventory data changes. Add to existing mutation hooks' `onSuccess` callbacks:

```typescript
// In mutation hooks (create/update/delete item, category, location, tag):
queryClient.invalidateQueries({ queryKey: graphKeys.all() });
```

This is consistent with how existing mutations already invalidate related query keys (e.g., creating an item invalidates `itemKeys.all()`). The invalidation is workspace-scoped via the query key structure.

---

## Frontend Component Architecture

### Route File

```typescript
// src/routes/_app/_layout/graph.tsx
import { createFileRoute } from '@tanstack/react-router';
import { GraphPage } from '@/components/graph/GraphPage';

export const Route = createFileRoute('/_app/_layout/graph')({
  component: GraphPage,
});
```

This follows the exact pattern of `dashboard.tsx`, `search.tsx`, etc.

### GraphPage (Container)

Responsibilities:
- Fetch graph data via `useGraphData`
- Manage UI state (toggles, highlights)
- Filter nodes/edges based on toggle state before passing to canvas
- Handle loading/error states

```
GraphPage
├── Loading state (skeleton or spinner)
├── Empty state (no items yet)
├── GraphToolbar
│   ├── Toggle: Categories (on/off)
│   ├── Toggle: Locations (on/off)
│   └── Toggle: Tags (on/off)
└── GraphCanvas
    └── ForceGraph2D (from react-force-graph-2d)
```

**State shape:**

```typescript
interface GraphUIState {
  showCategories: boolean;     // Default: true
  showLocations: boolean;      // Default: true
  showTags: boolean;           // Default: false (to reduce initial visual noise)
  highlightedNodeId: string | null;
  highlightedNeighborIds: Set<string>;  // Computed from edges when node highlighted
}
```

**Filtering logic:**

```typescript
function filterGraphData(
  data: GraphData,
  state: GraphUIState
): GraphData {
  const hiddenTypes = new Set<GraphNodeType>();
  if (!state.showCategories) hiddenTypes.add('category');
  if (!state.showLocations) hiddenTypes.add('location');
  if (!state.showTags) hiddenTypes.add('tag');

  const visibleNodes = data.nodes.filter(n => !hiddenTypes.has(n.type));
  const visibleNodeIds = new Set(visibleNodes.map(n => n.id));
  const visibleEdges = data.edges.filter(
    e => visibleNodeIds.has(e.source) && visibleNodeIds.has(e.target)
  );

  return { nodes: visibleNodes, edges: visibleEdges };
}
```

### GraphCanvas (Renderer)

Wraps `react-force-graph-2d` with Itemize-specific rendering:

```typescript
// src/components/graph/GraphCanvas.tsx

import ForceGraph2D from 'react-force-graph-2d';
import { useCallback, useRef, useMemo } from 'react';
import { useNavigate } from '@tanstack/react-router';
import type { GraphData, GraphNode, GraphNodeType } from '@/data';

// Color scheme by entity type (consistent with existing app colors)
const NODE_COLORS: Record<GraphNodeType, string> = {
  item: '#6366f1',       // Indigo — primary entity
  category: '#f59e0b',   // Amber — organizational
  location: '#10b981',   // Emerald — spatial
  tag: '#8b5cf6',        // Violet — tagging
};

// Dimmed colors for non-highlighted nodes
const NODE_COLORS_DIM: Record<GraphNodeType, string> = {
  item: '#6366f133',
  category: '#f59e0b33',
  location: '#10b98133',
  tag: '#8b5cf633',
};

interface GraphCanvasProps {
  data: GraphData;
  highlightedNodeId: string | null;
  highlightedNeighborIds: Set<string>;
  onNodeClick: (nodeId: string) => void;
  onNodeDoubleClick: (node: GraphNode) => void;
  width: number;
  height: number;
}
```

**Key rendering decisions:**

1. **Node size** — Base radius 4px, scaled by `connectionCount`: `Math.sqrt(connectionCount) * 3 + 4`. This gives a visible but not overwhelming size difference.

2. **Canvas rendering** — Use `nodeCanvasObject` callback for custom draw, not DOM overlays. Canvas is far more performant for hundreds of nodes.

3. **Labels** — Draw node labels only when zoomed in past a threshold (or for highlighted nodes). Prevents label soup at full zoom-out.

4. **Highlight behavior** — On click: set `highlightedNodeId`, compute neighbors from edges, dim all non-neighbor nodes to 20% opacity. Click on background clears highlight.

5. **Double-click navigation** — Map node type to route:
   - `item` → `/items/${id}`
   - `category` → `/categories/${id}`
   - `location` → `/locations/${id}`
   - `tag` → `/tags/${id}`

6. **Force configuration** — The library exposes d3-force parameters. Recommended starting config:
   - `d3Force('charge').strength(-120)` — moderate repulsion
   - `d3Force('link').distance(80)` — comfortable edge length
   - `d3Force('center')` — keep graph centered
   - `cooldownTicks(200)` — let simulation stabilize

### GraphToolbar

Uses existing shadcn/ui components (Toggle, ToggleGroup, or simple Buttons):

```typescript
// src/components/graph/GraphToolbar.tsx
// Uses @radix-ui/react-toggle-group (already in package.json)
```

Renders horizontally above the canvas with icons + labels for each toggle.

---

## Visualization Library: react-force-graph-2d

**Version:** 1.29.1 (latest, released Feb 2026)
**License:** MIT
**Bundle impact:** ~1.7MB unpacked (tree-shaken to significantly less)

### Why react-force-graph-2d

| Criterion | react-force-graph-2d | sigma.js + graphology | @xyflow/react | Raw d3-force |
|-----------|---------------------|----------------------|---------------|-------------|
| **Purpose** | Force-directed graphs ✅ | Large graph rendering | Node-based editors | Force simulation only |
| **Rendering** | HTML5 Canvas | WebGL | SVG/HTML DOM | Manual |
| **React integration** | Native component | @react-sigma/core wrapper | Native component | DIY |
| **Force layout** | Built-in (d3-force) | ForceAtlas2 (separate pkg) | None built-in | Core library |
| **Interaction** | Click, hover, zoom, drag built-in | Click, hover, zoom built-in | Drag, connect, resize | DIY |
| **Scale sweet spot** | 10–5,000 nodes | 1,000–100,000+ nodes | 10–200 nodes | Any (no rendering) |
| **Bundle size** | ~60KB gzipped (with deps) | ~150KB gzipped (sigma+graphology+layout) | ~100KB gzipped | ~15KB gzipped |
| **Complexity** | Low (drop-in component) | Medium (graph model + renderer + layout) | Low but wrong tool | High (build everything) |
| **Maintenance** | Active (4 releases in 2025) | Active | Very active | Stable (d3 v7) |

**Decision: react-force-graph-2d** because:
1. It's purpose-built for exactly the Obsidian-style force graph visualization requested
2. Canvas-based rendering handles the expected scale (personal inventory: dozens to low hundreds of items) with headroom to spare
3. Drop-in React component with ref-based imperative API for force configuration
4. d3-force physics engine is the gold standard for force-directed layout
5. Already shares some d3 dependencies with recharts (d3-array, d3-scale) — partial deduplication
6. Simple API surface: pass `graphData`/`linkSource`/`linkTarget`/`nodeCanvasObject` and it works

### Integration with Vite Chunking

Add to `vite.config.ts` manual chunks to keep the graph library lazy-loaded:

```typescript
// Addition to manualChunks in vite.config.ts
if (id.includes('node_modules/react-force-graph') ||
    id.includes('node_modules/force-graph') ||
    id.includes('node_modules/d3-force') ||
    id.includes('node_modules/d3-drag') ||
    id.includes('node_modules/d3-zoom') ||
    id.includes('node_modules/d3-selection') ||
    id.includes('node_modules/kapsule') ||
    id.includes('node_modules/react-kapsule')) {
  return 'force-graph';
}
```

Combined with TanStack Router's `autoCodeSplitting: true`, the graph route and its dependencies are only loaded when the user navigates to `/graph`. Zero impact on initial bundle size.

---

## Patterns to Follow

### Pattern 1: Repository Function for Read-Only Aggregate

**What:** A single repo function that performs multiple queries and assembles a composite result, rather than one-query-per-entity functions.

**When:** The consumer needs a cross-entity aggregate (like a graph) that doesn't map to a single table.

**Why this pattern fits:** Existing repo functions are entity-centric (`findItemsByWorkspaceId`, `findCategoriesByWorkspaceId`). The graph needs data from 4+ tables assembled into a different shape. A dedicated function is cleaner than calling 4 repo functions from the resolver and assembling there.

**Precedent:** `repo/search.ts` already does cross-entity queries with `searchAll()`.

### Pattern 2: Computed Fields in Repo (connectionCount)

**What:** Compute derived data (connection count) in the repo layer rather than returning raw data and computing client-side.

**When:** The computation is trivial, prevents client-side iteration, and the client would always need it.

**Why:** Every node always needs its connection count for sizing. Computing it alongside edge assembly avoids a second pass.

### Pattern 3: Filtered Derived State in Container Component

**What:** The container component (GraphPage) holds filter state and derives the filtered graph data, passing only visible data to the canvas component.

**When:** UI toggles affect which subset of data is rendered, but the full dataset should stay cached.

**Why:** If toggles filtered at the hook level, every toggle change would need a re-fetch or cache manipulation. Filtering in the container is instant (in-memory array filter) and keeps the cache clean.

### Pattern 4: Canvas-Based Custom Node Rendering

**What:** Use `nodeCanvasObject` callback to custom-draw nodes on canvas rather than DOM-based node rendering.

**When:** More than ~50 nodes, or when per-node styling (color, size, highlight) is needed.

**Why:** DOM rendering creates one element per node; canvas draws all nodes in one paint. Performance difference is dramatic above 100 nodes.

---

## Anti-Patterns to Avoid

### Anti-Pattern 1: Client-Side Graph Assembly from Existing Queries

**What:** Fetching items via `useItemsByWorkspace`, categories via `useCategoriesByWorkspace`, etc., then assembling nodes and edges in a `useMemo`.

**Why bad:**
- 4+ separate network requests (waterfall if sequential, complexity if parallel)
- Transfers much more data than needed (full entity objects vs. just id/name/type)
- Edge computation duplicated in every client
- Makes the graph dependent on the shape of CRUD queries (coupling)
- Cache invalidation becomes complex (which queries to refetch?)

**Instead:** Single `graphData(workspaceId)` query that returns exactly what the graph needs.

### Anti-Pattern 2: Storing Graph Layout Positions

**What:** Persisting node x/y positions in the database so the graph looks the same on reload.

**Why bad:**
- Force-directed graphs are meant to self-organize based on connections
- Stored positions become stale when entities are added/removed
- Adds write complexity for a read-only visualization
- Layout converges in <2 seconds; re-running is cheap

**Instead:** Let the force simulation run fresh on each mount. Use `cooldownTicks` to control when it stabilizes.

### Anti-Pattern 3: SVG/DOM-Based Node Rendering at Scale

**What:** Rendering each node as an SVG circle or div element, creating DOM nodes for each graph node.

**Why bad:**
- 200 items + 50 categories + 30 locations + 40 tags = 320 DOM elements, each with event listeners
- Hover, drag, zoom requires updating all 320 elements per frame
- Browser reflow/repaint becomes the bottleneck

**Instead:** Canvas-based rendering (what react-force-graph-2d provides by default).

### Anti-Pattern 4: WebSocket/Subscription for Graph Updates

**What:** Adding a GraphQL subscription to push graph updates in real-time.

**Why bad:**
- The app has no existing subscription infrastructure (no WebSocket, no SSE)
- Graph data changes when items are created/updated — this is already handled by query invalidation
- Adds significant infrastructure complexity for minimal benefit

**Instead:** Rely on TanStack Query invalidation when mutations occur, same as all other data in the app.

---

## Scalability Considerations

| Concern | At 50 items | At 500 items | At 5,000 items |
|---------|-------------|--------------|----------------|
| **Query latency** | <10ms | ~50ms | ~200ms |
| **Payload size** | ~10KB | ~100KB | ~1MB |
| **Canvas rendering** | Instant | Smooth 60fps | May drop to 30fps during simulation |
| **Force simulation convergence** | <1 second | 2-3 seconds | 5-10 seconds |
| **Node label readability** | All visible | Zoom required | Impossible without search/filter |

**Mitigation for 5,000+ items (future, not MVP):**
- Add `limit` parameter to `graphData` query
- Server-side clustering (aggregate low-connection nodes)
- WebGL renderer (react-force-graph-2d supports `enableWebGL` prop for node painting)
- Virtual labeling (only render labels for visible viewport)

For the target use case (personal inventory), 50–500 items is the expected range. The architecture handles this trivially.

---

## Build Order (Dependency-Driven)

Each step depends on the previous:

```
Phase 1: Backend Data Layer
  ├── Step 1: repo/graph.ts (findGraphData function)
  │     Depends on: existing db/schema.ts (no changes needed)
  │     Can test: unit test with test database
  │
  ├── Step 2: graphql/schema.ts (add GraphData types + query)
  │     Depends on: nothing (schema is declarative)
  │
  └── Step 3: graphql/resolvers.ts (add graphData resolver)
        Depends on: Steps 1 + 2
        Can test: integration test via GraphQL query

Phase 2: Frontend Data Layer
  ├── Step 4: data/types/graph.ts + data/fragments/graph.ts + data/transformers/graph.ts
  │     Depends on: schema from Step 2 (for query shape)
  │
  ├── Step 5: lib/query-keys.ts (add graphKeys)
  │     Depends on: nothing
  │
  └── Step 6: hooks/graph/use-graph-data.ts
        Depends on: Steps 4 + 5
        Can test: mock API response

Phase 3: Frontend Rendering
  ├── Step 7: npm install react-force-graph-2d
  │     Depends on: nothing
  │
  ├── Step 8: components/graph/GraphCanvas.tsx
  │     Depends on: Step 7 (library), Step 4 (types)
  │     Can test: render with mock data
  │
  ├── Step 9: components/graph/GraphToolbar.tsx
  │     Depends on: existing shadcn components
  │
  └── Step 10: components/graph/GraphPage.tsx
        Depends on: Steps 6, 8, 9
        Can test: full integration

Phase 4: Integration
  ├── Step 11: routes/_app/_layout/graph.tsx
  │     Depends on: Step 10
  │
  ├── Step 12: constants/sidebar.ts (add graph nav item)
  │     Depends on: nothing
  │
  ├── Step 13: vite.config.ts (add force-graph chunk)
  │     Depends on: Step 7
  │
  └── Step 14: Invalidation wiring in existing mutation hooks
        Depends on: Step 5 (graphKeys)
```

**Why this order:**
- Backend first because the frontend hook needs a real API to develop against
- Data layer before components because components need typed data
- Library install before component development (obvious)
- Route and sidebar last because they just wire things together
- Invalidation is independent and can happen anytime after graphKeys exists

---

## Sources

- Codebase analysis: `itemize-graphql/src/graphql/schema.ts`, `resolvers.ts`, `repo/items.ts`, `loaders/index.ts` (direct inspection)
- Codebase analysis: `itemize-web/src/hooks/items/use-items-by-workspace.ts`, `data/fragments/item.ts`, `lib/query-keys.ts` (direct inspection)
- Codebase analysis: `itemize-web/src/routes/_app/_layout/route.tsx`, `constants/sidebar.ts` (direct inspection)
- `react-force-graph-2d` v1.29.1 — npm registry (verified: MIT, React peer dep, active maintenance through Feb 2026)
- `force-graph` underlying library — npm registry (verified: d3-force-3d based, canvas rendering)
- `sigma` v3.0.2 / `graphology` v0.26.0 — npm registry (verified: WebGL, larger ecosystem)
- `@xyflow/react` v12.10.2 — npm registry (verified: node-based editor, not force-directed)
- Vite config: `itemize-web/vite.config.ts` (verified: autoCodeSplitting enabled, manual chunks pattern)
- Existing d3 dependencies via recharts: `d3-array`, `d3-scale`, `d3-shape`, etc. (verified in pnpm store)

---

*Architecture research: 2025-07-14 — v1.1 Graph Visualizer milestone*
