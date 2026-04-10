---
phase: 05-backend-graph-api
plan: 02
subsystem: graphql-api
tags: [graphql, schema, resolver, auth, graph-data]
dependency_graph:
  requires: [05-01]
  provides: [graphData-query, graph-types]
  affects: [itemize-graphql/src/graphql/schema.ts, itemize-graphql/src/graphql/resolvers.ts]
tech_stack:
  added: []
  patterns: [resolver-auth-pattern, zod-validation-reuse]
key_files:
  modified:
    - itemize-graphql/src/graphql/schema.ts
    - itemize-graphql/src/graphql/resolvers.ts
decisions:
  - "parent_child underscore in GraphQL enum — hyphens not allowed in GraphQL enum values, follows existing like_new convention"
  - "Reuse workspaceIdParamSchema — no new Zod schema needed, existing UUID validation sufficient"
metrics:
  duration: 3min
  completed: "2026-04-10T06:06:45Z"
  tasks_completed: 2
  tasks_total: 2
  files_modified: 2
requirements:
  - GAPI-01
  - GAPI-02
---

# Phase 05 Plan 02: GraphQL Schema & Resolver for Graph Data Summary

Wire getGraphData repo function into GraphQL API — SDL types for graph data and resolver with workspace auth enforcement using requireWorkspaceMembership.

## What Was Done

### Task 1: Add graph types and query to GraphQL schema
**Commit:** `b63a702`

Added to `itemize-graphql/src/graphql/schema.ts`:
- `graphData(workspaceId: ID!): GraphData!` query in the Query type
- `GraphNodeType` enum: `item`, `category`, `location`
- `GraphEdgeType` enum: `category`, `location`, `parent_child`
- `GraphNode` type: `id`, `label`, `type`, `connectionCount`
- `GraphEdge` type: `source`, `target`, `type`
- `GraphData` type: `nodes`, `edges`

No tag types included (per D-05 decision — tags deferred to v1.2).

### Task 2: Add graphData resolver with auth enforcement
**Commit:** `7c0692e`

Added to `itemize-graphql/src/graphql/resolvers.ts`:
- Import of `getGraphData` from `../repo/graph.js`
- `graphData` resolver following existing pattern: validate → auth → call repo
- Input validation via `workspaceIdParamSchema` (Zod UUID check)
- Auth enforcement via `requireWorkspaceMembership(context.auth, validatedArgs.workspaceId)`
- Returns `getGraphData(validatedArgs.workspaceId)` directly

## Decisions Made

| Decision | Rationale |
|----------|-----------|
| `parent_child` underscore in GraphEdgeType enum | GraphQL enums don't allow hyphens; follows existing `like_new` convention in ItemCondition enum |
| Reuse `workspaceIdParamSchema` for validation | Existing Zod schema provides UUID validation; no need for custom graph-specific schema |

## Verification Results

1. ✅ TypeScript compilation (`tsc --noEmit`) — passes
2. ✅ Graph unit tests (9/9) — all pass
3. ✅ `graphData` query defined in schema
4. ✅ `graphData` resolver implemented with auth
5. ✅ `requireWorkspaceMembership` called in resolver
6. ✅ `getGraphData` repo function called in resolver

## Deviations from Plan

None — plan executed exactly as written.

## Known Stubs

None — all types and resolver are fully wired to the repo function from Plan 01.
