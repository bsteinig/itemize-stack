---
phase: 06-graph-page-core-visualization
plan: 01
subsystem: ui
tags: [react-force-graph-2d, tanstack-query, graphql, cache-invalidation, sidebar]

# Dependency graph
requires:
  - phase: 05-backend-graph-api
    provides: graphData GraphQL query serving nodes/edges with auth and soft-delete filtering
provides:
  - GraphNodeData, GraphEdgeData, GraphData TypeScript interfaces matching GraphQL schema
  - GRAPH_DATA_QUERY GraphQL query string for graphData endpoint
  - useGraphData TanStack Query hook with 5-min staleTime
  - graphKeys query key factory for cache management
  - Graph cache invalidation wired to all entity CRUD mutation strategies
  - Graph sidebar nav entry at /graph with lucide:waypoints icon
  - react-force-graph-2d dependency installed for Plan 02
affects: [06-02-graph-page-visualization-component]

# Tech tracking
tech-stack:
  added: [react-force-graph-2d@1.29.1]
  patterns: [graph query key factory, graph cache invalidation on entity CRUD]

key-files:
  created:
    - itemize-web/src/data/types/graph.ts
    - itemize-web/src/data/fragments/graph.ts
    - itemize-web/src/hooks/graph/use-graph-data.ts
    - itemize-web/src/hooks/graph/index.ts
  modified:
    - itemize-web/src/lib/query-keys.ts
    - itemize-web/src/lib/invalidation-registry.ts
    - itemize-web/src/constants/sidebar.ts
    - itemize-web/src/data/types/index.ts
    - itemize-web/src/data/fragments/index.ts

key-decisions:
  - "5-minute staleTime on useGraphData — graph data doesn't change frequently, reduces refetch pressure"
  - "graphKeys.all() invalidation on all entity mutations — broader than needed but ensures graph freshness"

patterns-established:
  - "Graph query key factory: graphKeys.all() and graphKeys.data(workspaceId) for cache management"

requirements-completed: [GINT-07, GVIZ-08]

# Metrics
duration: 4min
completed: 2026-04-12
---

# Phase 06 Plan 01: Graph Data Layer Summary

**TanStack Query data layer for graph visualization — types, GraphQL query, useGraphData hook, cache invalidation across 14 entity mutation strategies, and sidebar nav entry**

## Performance

- **Duration:** 4 min
- **Started:** 2026-04-12T16:26:44Z
- **Completed:** 2026-04-12T16:30:44Z
- **Tasks:** 2
- **Files modified:** 9

## Accomplishments
- Created TypeScript interfaces (GraphNodeData, GraphEdgeData, GraphData) matching the Phase 05 GraphQL schema
- Built useGraphData TanStack Query hook with graphqlClient.request, graphKeys cache factory, and barrel exports
- Wired graphKeys.all() invalidation into 14 entity mutation strategies (item/category/location CRUD + pipeline accept)
- Added Graph sidebar navigation entry at /graph with lucide:waypoints icon
- Installed react-force-graph-2d dependency for Plan 02's visualization component

## Task Commits

Each task was committed atomically:

1. **Task 1: Create graph data layer — types, fragment, query keys, hook, barrel exports** - `7c3a7e9` (feat)
2. **Task 2: Wire cache invalidation for graph data + add Graph sidebar nav entry** - `bf919e5` (feat)

## Files Created/Modified
- `itemize-web/src/data/types/graph.ts` - GraphNodeType, GraphEdgeType, GraphNodeData, GraphEdgeData, GraphData interfaces
- `itemize-web/src/data/fragments/graph.ts` - GRAPH_DATA_QUERY GraphQL query string
- `itemize-web/src/hooks/graph/use-graph-data.ts` - useGraphData TanStack Query hook
- `itemize-web/src/hooks/graph/index.ts` - Barrel export for graph hooks
- `itemize-web/src/lib/query-keys.ts` - Added graphKeys factory (all, data)
- `itemize-web/src/data/types/index.ts` - Added graph re-export
- `itemize-web/src/data/fragments/index.ts` - Added graph re-export
- `itemize-web/src/lib/invalidation-registry.ts` - Added graphKeys.all() to 14 mutation strategies
- `itemize-web/src/constants/sidebar.ts` - Added Graph nav entry
- `itemize-web/package.json` - Added react-force-graph-2d dependency

## Decisions Made
- Used 5-minute staleTime on useGraphData to reduce unnecessary refetches since graph topology changes infrequently
- Applied broad graphKeys.all() invalidation to all entity mutations rather than workspace-scoped — ensures graph freshness without complexity

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- All data plumbing complete for Plan 02's visualization component
- useGraphData hook ready to consume in GraphPage component
- react-force-graph-2d installed and ready for import
- Cache invalidation ensures graph stays fresh on entity CRUD
- Sidebar nav entry provides navigation to /graph (route to be created in Plan 02)

---
*Phase: 06-graph-page-core-visualization*
*Completed: 2026-04-12*
