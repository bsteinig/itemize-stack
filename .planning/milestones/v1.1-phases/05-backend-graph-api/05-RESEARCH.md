# Phase 05: Backend Graph API - Research

**Researched:** 2025-07-21
**Domain:** GraphQL API / Drizzle ORM query composition / Graph data assembly
**Confidence:** HIGH

## Summary

Phase 05 adds a single read-only `graphData(workspaceId)` GraphQL query that returns all nodes (items, categories, locations) and edges (category, location, parent-child) for a workspace. No new database tables are needed — this is a read-only view over existing `items`, `categories`, and `locations` tables.

The implementation follows established Itemize patterns exactly: new repo file (`src/repo/graph.ts`), new types + query in `schema.ts`, new resolver in `resolvers.ts`, Zod validation, `requireWorkspaceMembership()` auth. The query strategy is 3 parallel Drizzle selects (one per entity table) with workspace-scoping and soft-delete filtering, followed by JS post-processing to assemble nodes, derive edges from item FK columns (`categoryId`, `locationId`, `parentId`), validate edges against the filtered node set, and compute `connectionCount` per node.

**Primary recommendation:** Use 3 parallel `db.select()` Drizzle queries (not raw SQL, not UNION) to fetch items/categories/locations, then assemble the graph data structure in TypeScript. This is the simplest, most testable approach that stays consistent with existing repo patterns.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Minimal node fields: `id`, `label` (entity name), `type` (item/category/location), `connectionCount` (total edges). No extra metadata (color, image URL, description) in v1.
- **D-02:** Three node types: `item`, `category`, `location`. Tags are NOT nodes.
- **D-03:** Three edge types only: `item→category` (categoryId FK), `item→location` (locationId FK), `item→item` (parentId FK, parent-child). Tag edges deferred to v1.2.
- **D-04:** Each edge carries: `source` (node id), `target` (node id), `type` (category/location/parent-child).
- **D-05:** Tags excluded entirely from graph API in v1. No tag nodes, no tag edges.
- **D-06:** Follow existing Itemize patterns exactly: `requireWorkspaceMembership()` for auth, `eq(table.deleted, false)` for soft-delete, workspace_id scoping on all queries.

### Agent's Discretion
- Query performance strategy (single query vs multiple, join strategy)
- Edge validation (ensuring edges don't reference nodes excluded by soft-delete)
- `connectionCount` computation approach (COUNT in SQL vs post-processing)
- GraphQL type naming (`GraphData`, `GraphNode`, `GraphEdge` or similar)

### Deferred Ideas (OUT OF SCOPE)
- Tag nodes and tag edges — v1.2 milestone
- Node metadata enrichment (category color, item thumbnail URL) — add when Phase 06 needs it
- Server-side filtering (filter by category, location, etc.) — add if client-side filtering proves insufficient
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| GAPI-01 | Backend serves graph data via dedicated GraphQL query returning nodes and edges in a single response | New `graphData(workspaceId: ID!)` query returning `GraphData` type with `nodes: [GraphNode!]!` and `edges: [GraphEdge!]!`. Repo function fetches 3 entity tables in parallel, assembles in JS. |
| GAPI-02 | Graph query enforces authentication and workspace membership | Standard `requireWorkspaceMembership(context.auth, workspaceId)` call in resolver, identical to existing `items`/`categories`/`locations` resolvers. |
| GAPI-03 | Graph query filters out soft-deleted entities and validates edges against filtered node set | All 3 queries include `eq(table.deleted, false)`. After node assembly, edge derivation only produces edges where BOTH source AND target exist in the node set (Set-based lookup). |
| GAPI-04 | Each node includes a precomputed total connection count | Post-processing: after building all edges, count edges per node ID using a Map. O(edges) scan, no extra SQL needed. |
</phase_requirements>

## Standard Stack

### Core (already installed — no new dependencies)
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| drizzle-orm | 0.44.6 | SQL query builder for items/categories/locations selects | Already used in all repo files |
| mercurius | 16.4.0 | GraphQL server — schema types + resolvers | Existing GraphQL infrastructure |
| zod | 4.1.12 | Input validation for `workspaceId` arg | Existing validation pattern |
| vitest | 3.2.4 | Test runner with in-memory SQLite | Existing test infrastructure |

### Supporting (already installed)
| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| better-sqlite3 | (test dep) | In-memory test database | Test infrastructure via `useDatabaseTest()` |
| uuid | 13.0.0 | UUID generation for test data | Test helpers |

### New Dependencies
None. This phase uses only existing libraries.

## Architecture Patterns

### Recommended Project Structure
```
itemize-graphql/src/
├── repo/
│   └── graph.ts              # NEW: getGraphData(workspaceId) repo function
├── graphql/
│   ├── schema.ts             # MODIFIED: add GraphData/GraphNode/GraphEdge types + graphData query
│   └── resolvers.ts          # MODIFIED: add graphData resolver
├── validation/
│   └── schemas.ts            # MODIFIED: reuse existing workspaceIdParamSchema (no new schema needed)
tests/
└── unit/
    └── repo/
        └── graph.test.ts     # NEW: graph repo tests
```

### Pattern 1: Repo Function — 3 Parallel Queries + JS Assembly
**What:** Fetch items, categories, locations in parallel via `Promise.all()`, then assemble nodes and edges in TypeScript.
**When to use:** When composing data from multiple tables with different schemas into a unified response shape.
**Why not UNION ALL:** The three tables have different column sets (items have `categoryId`/`locationId`/`parentId`; categories/locations don't). A UNION would require aliasing and NULL padding, making it harder to read and losing Drizzle type safety. Separate queries are clearer and the project's `search.ts` already establishes the pattern of per-entity queries with JS assembly.

**Example:**
```typescript
// src/repo/graph.ts
import { getDb } from '../db/index.js';
import { items, categories, locations } from '../db/schema.js';
import { eq, and } from 'drizzle-orm';

export interface GraphNode {
  id: string;
  label: string;
  type: 'item' | 'category' | 'location';
  connectionCount: number;
}

export interface GraphEdge {
  source: string;
  target: string;
  type: 'category' | 'location' | 'parent-child';
}

export interface GraphData {
  nodes: GraphNode[];
  edges: GraphEdge[];
}

export async function getGraphData(workspaceId: string): Promise<GraphData> {
  const db = await getDb();

  // 1. Fetch all non-deleted entities in parallel
  const [itemRows, categoryRows, locationRows] = await Promise.all([
    db.select({ id: items.id, name: items.name, categoryId: items.categoryId, locationId: items.locationId, parentId: items.parentId })
      .from(items)
      .where(and(eq(items.workspaceId, workspaceId), eq(items.deleted, false))),
    db.select({ id: categories.id, name: categories.name })
      .from(categories)
      .where(and(eq(categories.workspaceId, workspaceId), eq(categories.deleted, false))),
    db.select({ id: locations.id, name: locations.name })
      .from(locations)
      .where(and(eq(locations.workspaceId, workspaceId), eq(locations.deleted, false))),
  ]);

  // 2. Build node ID set for edge validation
  const nodeIds = new Set<string>();
  const nodes: GraphNode[] = [];

  for (const row of itemRows) {
    nodeIds.add(row.id);
    nodes.push({ id: row.id, label: row.name, type: 'item', connectionCount: 0 });
  }
  for (const row of categoryRows) {
    nodeIds.add(row.id);
    nodes.push({ id: row.id, label: row.name, type: 'category', connectionCount: 0 });
  }
  for (const row of locationRows) {
    nodeIds.add(row.id);
    nodes.push({ id: row.id, label: row.name, type: 'location', connectionCount: 0 });
  }

  // 3. Derive edges from item FKs, validating both endpoints exist
  const edges: GraphEdge[] = [];
  for (const item of itemRows) {
    if (item.categoryId && nodeIds.has(item.categoryId)) {
      edges.push({ source: item.id, target: item.categoryId, type: 'category' });
    }
    if (item.locationId && nodeIds.has(item.locationId)) {
      edges.push({ source: item.id, target: item.locationId, type: 'location' });
    }
    if (item.parentId && nodeIds.has(item.parentId)) {
      edges.push({ source: item.id, target: item.parentId, type: 'parent-child' });
    }
  }

  // 4. Compute connectionCount per node
  const countMap = new Map<string, number>();
  for (const edge of edges) {
    countMap.set(edge.source, (countMap.get(edge.source) ?? 0) + 1);
    countMap.set(edge.target, (countMap.get(edge.target) ?? 0) + 1);
  }
  for (const node of nodes) {
    node.connectionCount = countMap.get(node.id) ?? 0;
  }

  return { nodes, edges };
}
```

### Pattern 2: Resolver — Auth + Validate + Repo Call
**What:** Standard resolver pattern identical to existing workspace-scoped queries.
**Example:**
```typescript
// In resolvers.ts Query section
graphData: async (
  _parent: unknown,
  args: { workspaceId: string },
  context: Context
) => {
  const validatedArgs = validate(workspaceIdParamSchema, args);
  await requireWorkspaceMembership(context.auth, validatedArgs.workspaceId);
  return getGraphData(validatedArgs.workspaceId);
},
```

### Pattern 3: GraphQL SDL Types
**What:** Add new types to the existing SDL string in `schema.ts`.
**Example:**
```graphql
# Added to Query type
graphData(workspaceId: ID!): GraphData!

# New types
enum GraphNodeType {
  item
  category
  location
}

enum GraphEdgeType {
  category
  location
  parent_child
}

type GraphNode {
  id: ID!
  label: String!
  type: GraphNodeType!
  connectionCount: Int!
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
```

### Pattern 4: Test Pattern — useDatabaseTest + Repo Tests
**What:** Follow existing unit test pattern from `tests/unit/tags.test.ts` — use `useDatabaseTest()` for setup/teardown, create test entities with helpers, call repo function directly.
**Example:**
```typescript
// tests/unit/repo/graph.test.ts
import { describe, it, expect } from 'vitest';
import { useDatabaseTest, createTestWorkspace, createTestItem, createTestCategory, createTestLocation } from '../../helpers/database.js';
import { getGraphData } from '../../../src/repo/graph.js';

describe('Graph Repository', () => {
  useDatabaseTest();

  it('should return nodes for all entity types', async () => {
    const { workspace, user } = await createTestWorkspace();
    const category = await createTestCategory(workspace.id, user.id);
    const location = await createTestLocation(workspace.id, user.id);
    await createTestItem(workspace.id, user.id, { categoryId: category.id, locationId: location.id });

    const result = await getGraphData(workspace.id);
    
    expect(result.nodes).toHaveLength(3); // 1 item + 1 category + 1 location
    expect(result.edges).toHaveLength(2); // item→category + item→location
  });
});
```

### Anti-Patterns to Avoid
- **Raw SQL UNION for nodes:** Items/categories/locations have different columns; UNION requires NULL padding, loses type safety, and is harder to maintain. Use separate typed Drizzle queries.
- **N+1 connectionCount queries:** Don't fetch count per node with separate SQL queries. Compute in post-processing from the edge list — it's O(edges) and requires zero additional DB calls.
- **Returning full entity objects as nodes:** D-01 specifies minimal fields only (`id`, `label`, `type`, `connectionCount`). Don't select `*` — use column-specific `db.select({...})` to minimize data transfer and keep the response lean.
- **Skipping edge validation:** An item's `categoryId` might reference a soft-deleted category. Always validate both edge endpoints exist in the filtered node set before including the edge.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Input validation | Custom arg checking | `validate(workspaceIdParamSchema, args)` | Existing Zod schema already validates UUID format for workspaceId |
| Auth/workspace scoping | Custom permission check | `requireWorkspaceMembership(context.auth, workspaceId)` | Battle-tested, handles auth + membership in one call |
| Soft-delete filtering | Custom deleted check | `eq(table.deleted, false)` in every query | Drizzle pattern used consistently across all repo files |
| Test database setup | Custom SQLite init | `useDatabaseTest()` from test helpers | Handles setup, teardown, and per-test clearing automatically |
| Test data creation | Manual INSERT calls | `createTestWorkspace()`, `createTestItem()`, etc. | Helpers handle all FK relationships and required fields correctly |

**Key insight:** This phase requires zero new libraries. Every building block (Drizzle queries, auth, validation, test infrastructure) is already established. The only new code is the assembly logic that transforms existing entity data into graph format.

## Common Pitfalls

### Pitfall 1: Ghost Edges from Soft-Deleted Entities
**What goes wrong:** An item has `categoryId = 'abc-123'` but category `abc-123` is soft-deleted (`deleted = true`). If edges are derived purely from item FKs without validating the target exists in the filtered node set, the graph will contain edges pointing to non-existent nodes.
**Why it happens:** FK relationships in the DB don't account for soft-delete status. The FK is still valid at the database level.
**How to avoid:** Build a `Set<string>` of all node IDs after fetching. When deriving edges, check `nodeIds.has(targetId)` before creating each edge.
**Warning signs:** Frontend graph rendering crashes or shows orphaned edges with no target node.

### Pitfall 2: Double-Counting connectionCount
**What goes wrong:** Each edge connects two nodes. If you only count edges where a node is the `source`, categories and locations will show 0 connections (they're always targets, never sources).
**Why it happens:** Edges are directional (item→category), but `connectionCount` should reflect total relationships regardless of direction.
**How to avoid:** Increment counts for BOTH `source` and `target` of every edge.
**Warning signs:** All category/location nodes show `connectionCount: 0` despite having items assigned to them.

### Pitfall 3: SQLite Boolean Differences in Tests
**What goes wrong:** Test queries using `eq(table.deleted, false)` may behave differently in SQLite vs PostgreSQL.
**Why it happens:** SQLite stores booleans as integers (0/1). The test helper `wrapSqliteForBooleans()` handles parameter binding, but Drizzle's `eq()` comparisons should work correctly because the helper already wraps the prepared statement methods.
**How to avoid:** The existing `wrapSqliteForBooleans()` in `tests/helpers/database.ts` handles this. No special action needed, but be aware if tests behave unexpectedly.
**Warning signs:** Queries return all rows (including deleted ones) in tests but work correctly in dev/prod.

### Pitfall 4: GraphQL Enum Naming — Hyphens Not Allowed
**What goes wrong:** Edge type `parent-child` contains a hyphen, which is not valid in GraphQL enum values.
**Why it happens:** GraphQL enums must be valid identifiers (letters, digits, underscores only).
**How to avoid:** Use `parent_child` as the GraphQL enum value. The existing codebase uses `like_new` in `ItemCondition` enum, establishing the underscore convention.
**Warning signs:** Schema validation error at server startup.

### Pitfall 5: Empty Workspace Returns
**What goes wrong:** A workspace with zero entities should return `{ nodes: [], edges: [] }`, not an error.
**Why it happens:** If the code doesn't handle the empty case explicitly, it might throw on empty arrays.
**How to avoid:** The parallel query + JS assembly pattern naturally handles this — empty SELECT results produce empty arrays, edge derivation loop has nothing to iterate, connectionCount stays 0.
**Warning signs:** GraphQL error on workspaces with no inventory data.

## Code Examples

### Existing Pattern: Workspace-Scoped Resolver with Auth
```typescript
// Source: itemize-graphql/src/graphql/resolvers.ts lines 268-301
items: async (
  _parent: unknown,
  args: { workspaceId: string; /* filters */ },
  context: Context
) => {
  const validatedArgs = validate(workspaceIdParamSchema, {
    workspaceId: args.workspaceId,
  });
  await requireWorkspaceMembership(context.auth, validatedArgs.workspaceId);
  return findItemsByWorkspaceId(validatedArgs.workspaceId, /* filters */);
},
```

### Existing Pattern: Drizzle Select with Soft-Delete
```typescript
// Source: itemize-graphql/src/repo/categories.ts lines 35-42
export async function findCategoriesByWorkspaceId(workspaceId: string): Promise<Category[]> {
  const db = await getDb();
  const result = await db
    .select()
    .from(categories)
    .where(and(eq(categories.workspaceId, workspaceId), eq(categories.deleted, false)));
  return normalizeTimestampsArray(result);
}
```

### Existing Pattern: Column-Specific Select (for minimal node fields)
```typescript
// Not yet used in this project for selects, but Drizzle supports partial selects:
const result = await db
  .select({ id: items.id, name: items.name, categoryId: items.categoryId })
  .from(items)
  .where(and(eq(items.workspaceId, workspaceId), eq(items.deleted, false)));
```

### Existing Pattern: Test with useDatabaseTest
```typescript
// Source: itemize-graphql/tests/unit/tags.test.ts lines 1-19
import { describe, it, expect } from 'vitest';
import { useDatabaseTest, createTestUser, createTestWorkspace } from '../helpers/database.js';
import { createTag, findTagById } from '../../src/repo/tags.js';

describe('Tag Repository', () => {
  useDatabaseTest();

  it('should create a tag', async () => {
    const { workspace } = await createTestWorkspace({ name: 'Test Workspace' });
    const tag = await createTag({ /* ... */ });
    expect(tag).toBeDefined();
  });
});
```

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Vitest 3.2.4 |
| Config file | `itemize-graphql/vitest.config.ts` |
| Quick run command | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts` |
| Full suite command | `cd itemize-graphql && npx vitest run` |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| GAPI-01 | Returns nodes and edges for workspace entities | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "returns nodes and edges"` | ❌ Wave 0 |
| GAPI-01 | Returns empty graph for empty workspace | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "empty workspace"` | ❌ Wave 0 |
| GAPI-01 | Nodes contain correct types (item, category, location) | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "node types"` | ❌ Wave 0 |
| GAPI-02 | Unauthenticated request rejected | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "auth"` | ❌ Wave 0 |
| GAPI-02 | Non-member cannot access workspace graph | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "membership"` | ❌ Wave 0 |
| GAPI-03 | Soft-deleted entities excluded from nodes | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "soft-deleted"` | ❌ Wave 0 |
| GAPI-03 | Edges referencing deleted entities excluded | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "ghost edges"` | ❌ Wave 0 |
| GAPI-04 | connectionCount reflects total edges per node | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "connectionCount"` | ❌ Wave 0 |
| GAPI-04 | connectionCount counts both directions | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "both directions"` | ❌ Wave 0 |

### Sampling Rate
- **Per task commit:** `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts`
- **Per wave merge:** `cd itemize-graphql && npx vitest run`
- **Phase gate:** Full suite green before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `tests/unit/repo/graph.test.ts` — covers GAPI-01, GAPI-02, GAPI-03, GAPI-04 (repo-level tests)
- Framework install: Not needed — Vitest already configured and working

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| Raw SQL strings | Drizzle ORM typed queries | Established in project | Type-safe queries, no raw SQL needed for this phase |
| Full entity returns | Column-specific selects | Drizzle 0.28+ | Use `db.select({id, name, ...})` for minimal graph node data |

**Deprecated/outdated:**
- Nothing relevant — all project dependencies are current.

## Open Questions

1. **GraphQL Enum Value for parent-child**
   - What we know: GraphQL enums can't contain hyphens. The project uses `like_new` convention with underscores.
   - What's unclear: Whether frontend should also use `parent_child` or if a mapping layer is preferred.
   - Recommendation: Use `parent_child` in GraphQL (consistent with `like_new`), map to display string on frontend.

2. **Performance at Scale**
   - What we know: Personal inventory workspaces are small (typically <1000 items). Three parallel simple queries will be fast.
   - What's unclear: Behavior at scale with thousands of items with many relationships.
   - Recommendation: Not a concern for v1. If needed later, add workspace-level caching or server-side pagination. The architecture doc explicitly states "Inventory graphs are small and consistent."

## Sources

### Primary (HIGH confidence)
- **Codebase inspection** — `itemize-graphql/src/repo/items.ts`, `categories.ts`, `locations.ts` — repo function patterns
- **Codebase inspection** — `itemize-graphql/src/graphql/schema.ts` — SDL type definition patterns
- **Codebase inspection** — `itemize-graphql/src/graphql/resolvers.ts` — resolver auth/validation patterns
- **Codebase inspection** — `itemize-graphql/src/db/schema.ts` — DB schema: items.categoryId, items.locationId, items.parentId FKs
- **Codebase inspection** — `itemize-graphql/src/auth/context.ts` — `requireWorkspaceMembership()` implementation
- **Codebase inspection** — `itemize-graphql/tests/unit/tags.test.ts` — `useDatabaseTest()` pattern
- **Codebase inspection** — `itemize-graphql/tests/helpers/database.ts` — test helpers for creating entities

### Secondary (MEDIUM confidence)
- **CONTEXT.md** — D-01 through D-06 decisions constraining graph data shape and auth approach
- **REQUIREMENTS.md** — GAPI-01 through GAPI-04 requirement definitions

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — All libraries already installed and in use. Zero new dependencies.
- Architecture: HIGH — Follows exact existing patterns from the codebase (repo/resolver/schema). No novel patterns needed.
- Pitfalls: HIGH — Ghost edges and double-counting identified from analyzing the data model. GraphQL enum constraint verified against existing `ItemCondition` enum.

**Research date:** 2025-07-21
**Valid until:** 2025-08-21 (stable — no external dependencies or fast-moving libraries involved)
