---
phase: 05-backend-graph-api
plan: 01
title: "Graph Data Repository"
subsystem: backend-graphql
tags: [graph, repo, tdd, drizzle]
dependency_graph:
  requires: []
  provides: ["getGraphData", "GraphNode", "GraphEdge", "GraphData"]
  affects: ["itemize-graphql/src/repo/graph.ts"]
tech_stack:
  added: []
  patterns: ["3 parallel Drizzle queries", "Set-based edge validation", "Map-based connectionCount"]
key_files:
  created:
    - itemize-graphql/src/repo/graph.ts
    - itemize-graphql/tests/unit/repo/graph.test.ts
  modified: []
decisions:
  - "3 parallel queries over UNION: different column sets per entity table, cleaner Drizzle types"
  - "Set-based ghost edge exclusion: O(1) lookup for edge validation against filtered node set"
  - "Map-based connectionCount: post-processing in JS, no extra SQL needed"
metrics:
  duration: "4min"
  completed: "2026-04-10T05:59:00Z"
  tasks: 2
  files: 2
---

# Phase 05 Plan 01: Graph Data Repository Summary

TDD-driven graph repo function — 3 parallel Drizzle queries, Set-based ghost edge exclusion, Map-based bidirectional connectionCount computation

## What Was Built

### getGraphData repo function (`itemize-graphql/src/repo/graph.ts`)
- Exported interfaces: `GraphNode`, `GraphEdge`, `GraphData`
- `getGraphData(workspaceId: string): Promise<GraphData>` — core data layer
- 3 parallel `db.select()` queries (items, categories, locations) with workspace scoping + `eq(deleted, false)`
- Edge derivation from item FK columns: `categoryId` → category edge, `locationId` → location edge, `parentId` → parent-child edge
- Ghost edge exclusion via `nodeIds` Set validation (both endpoints must exist in filtered node set)
- `connectionCount` computed bidirectionally (increments both source and target per edge)

### Test suite (`itemize-graphql/tests/unit/repo/graph.test.ts`)
- 9 test cases covering GAPI-01, GAPI-03, GAPI-04 behaviors
- GAPI-01: nodes/edges, empty workspace, correct node types, workspace scoping
- GAPI-03: soft-deleted entity exclusion, ghost edge exclusion
- GAPI-04: connectionCount per node, both directions, parent-child edges

## Requirements Covered

| Requirement | Status | Evidence |
|-------------|--------|----------|
| GAPI-01 | ✅ Verified | 4 tests: nodes/edges, empty, types, scoping |
| GAPI-03 | ✅ Verified | 2 tests: deleted exclusion, ghost edge exclusion |
| GAPI-04 | ✅ Verified | 3 tests: edge count, bidirectional, parent-child |

## Decisions Made

1. **3 parallel queries** — Items/categories/locations have different column sets; separate Drizzle selects preserve type safety vs UNION ALL
2. **Set-based edge validation** — Build `nodeIds` Set from filtered results, check `nodeIds.has()` before creating edges (O(1) per check)
3. **Map-based connectionCount** — Single O(edges) pass with a Map counter, incrementing both source and target per edge

## Commits

| Task | Type | Hash | Description |
|------|------|------|-------------|
| 1 | test | `fdf5e58` | RED phase — 9 failing test cases |
| 2 | feat | `6750e4d` | GREEN phase — getGraphData implementation, all tests pass |

## Deviations from Plan

None — plan executed exactly as written.

## Known Stubs

None — all data is wired to real DB queries.

## Self-Check: PASSED

- ✅ itemize-graphql/src/repo/graph.ts exists
- ✅ itemize-graphql/tests/unit/repo/graph.test.ts exists
- ✅ Commit fdf5e58 found (RED phase)
- ✅ Commit 6750e4d found (GREEN phase)
