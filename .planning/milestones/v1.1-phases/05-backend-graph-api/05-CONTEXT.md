# Phase 05: Backend Graph API - Context

**Gathered:** 2026-04-06
**Status:** Ready for planning

<domain>
## Phase Boundary

Dedicated GraphQL query serving graph nodes and edges with auth, workspace scoping, and soft-delete filtering. Returns a complete graph data structure for a workspace in a single response. No new database tables — read-only view over existing entities.

</domain>

<decisions>
## Implementation Decisions

### Node data shape
- **D-01:** Minimal node fields: `id`, `label` (entity name), `type` (item/category/location), `connectionCount` (total edges). No extra metadata (color, image URL, description) in v1 — fetch more later if needed.
- **D-02:** Three node types: `item`, `category`, `location`. Tags are NOT nodes.

### Edge types
- **D-03:** Three edge types only: `item→category` (categoryId FK), `item→location` (locationId FK), `item→item` (parentId FK, parent-child). Tag edges deferred to v1.2.
- **D-04:** Each edge carries: `source` (node id), `target` (node id), `type` (category/location/parent-child).

### Tag handling
- **D-05:** Tags are excluded entirely from the graph API in v1. No tag nodes, no tag edges. Tags come in v1.2 as toggleable nodes with their own edge type.

### Auth and scoping
- **D-06:** Follow existing Itemize patterns exactly: `requireWorkspaceMembership()` for auth, `eq(table.deleted, false)` for soft-delete, workspace_id scoping on all queries.

### Agent's Discretion
- Query performance strategy (single query vs multiple, join strategy)
- Edge validation (ensuring edges don't reference nodes excluded by soft-delete)
- `connectionCount` computation approach (COUNT in SQL vs post-processing)
- GraphQL type naming (`GraphData`, `GraphNode`, `GraphEdge` or similar)

</decisions>

<specifics>
## Specific Ideas

No specific requirements — follow existing Itemize repo/resolver/schema patterns exactly. The research recommends a single `graphData(workspaceId)` query returning `{ nodes, edges }`.

</specifics>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Existing patterns (follow these conventions)
- `itemize-graphql/src/repo/items.ts` — Repo function pattern: workspace scoping, soft-delete filtering, Drizzle query building, timestamp normalization
- `itemize-graphql/src/graphql/schema.ts` — GraphQL type/query definition pattern
- `itemize-graphql/src/graphql/resolvers.ts` — Resolver pattern: auth checks, validation, repo calls
- `itemize-graphql/src/db/schema.ts` — Database schema: items (categoryId, locationId, parentId FKs), categories, locations, tags, tagInstances

### Research (architecture decisions)
- `.planning/research/ARCHITECTURE.md` — Graph data flow, component architecture, build order
- `.planning/research/PITFALLS.md` — Over-fetching pitfall, soft-delete ghost nodes, stale cache

### Frontend integration points (read-only awareness)
- `itemize-web/src/lib/query-keys.ts` — Query key factory pattern (will need graphKeys added in Phase 06)
- `itemize-web/src/lib/invalidation-registry.ts` — Mutation invalidation pattern (will need graph wiring in Phase 06)

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `requireWorkspaceMembership(context.auth, workspaceId)` — Auth check used in all workspace-scoped resolvers
- `validate(schema, args)` — Zod-based input validation
- `normalizeTimestampsArray(results)` — Timestamp normalization for query results
- `eq()`, `and()`, `inArray()` — Drizzle ORM query utilities

### Established Patterns
- **Repo pattern:** One file per entity in `src/repo/`, exported async functions, workspace-scoped
- **Resolver pattern:** Validate args → check auth → call repo → return result
- **Soft-delete:** `eq(table.deleted, false)` on ALL entity queries
- **Schema pattern:** GraphQL SDL string in schema.ts, types + queries co-located

### Integration Points
- New file: `src/repo/graph.ts` — follows existing repo pattern
- Modified file: `src/graphql/schema.ts` — add GraphData/GraphNode/GraphEdge types + graphData query
- Modified file: `src/graphql/resolvers.ts` — add graphData resolver
- DB tables read (not modified): `items`, `categories`, `locations` — all have workspaceId + deleted columns
- Tag tables NOT used in v1 (deferred)

</code_context>

<deferred>
## Deferred Ideas

- Tag nodes and tag edges — v1.2 milestone
- Node metadata enrichment (category color, item thumbnail URL) — add when Phase 06 needs it
- Server-side filtering (filter by category, location, etc.) — add if client-side filtering proves insufficient

</deferred>

---

*Phase: 05-backend-graph-api*
*Context gathered: 2026-04-06*
