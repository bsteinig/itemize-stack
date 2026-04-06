---
phase: 04-review-ui-item-creation
plan: 00
title: "Test Scaffolds + GraphQL Schema + Pipeline Images Route"
subsystem: backend-api
tags: [graphql, schema, tests, pipeline-images, review]
dependency_graph:
  requires: []
  provides:
    - "GraphQL types: PipelineRun, ProposedItem, BoundingBox, AcceptedItemResult, AcceptAllResult"
    - "GraphQL enums: PipelineStatus, ProposedItemStatus"
    - "GraphQL query: pipelineRun(id)"
    - "GraphQL mutations: acceptProposedItem, rejectProposedItem, acceptAllProposedItems"
    - "GraphQL input: AcceptProposedItemInput"
    - "GraphQL scalar: JSON"
    - "Pipeline images route: /api/pipeline-images/:pipelineRunId/source/:variant"
    - "Pipeline images route: /api/pipeline-images/:pipelineRunId/crop/:cropIndex/:variant"
    - "Test contract: 23 it.todo() stubs for review service"
  affects:
    - "itemize-graphql/src/graphql/schema.ts"
    - "itemize-graphql/src/graphql/resolvers.ts"
    - "itemize-graphql/src/index.ts"
tech_stack:
  added: []
  patterns:
    - "JSON scalar type with GraphQLScalarType resolver for arbitrary JSON fields"
    - "Auth-gated pipeline image serving replicating images.ts pattern"
key_files:
  created:
    - "itemize-graphql/tests/unit/services/review.test.ts"
    - "itemize-graphql/src/routes/pipeline-images.ts"
  modified:
    - "itemize-graphql/src/graphql/schema.ts"
    - "itemize-graphql/src/graphql/resolvers.ts"
    - "itemize-graphql/src/index.ts"
decisions:
  - "Used StorageProvider.retrieve() instead of plan's .read() — adapted to actual interface (Rule 1 auto-fix)"
  - "Added scalar JSON + GraphQLScalarType resolver to support extractedMetadata/userEdits JSON fields"
metrics:
  duration: "7min"
  completed: "2026-04-06T02:02:07Z"
  tasks: 2
  files: 5
---

# Phase 04 Plan 00: Test Scaffolds + GraphQL Schema + Pipeline Images Route Summary

**One-liner:** Review service test contract (23 stubs), GraphQL schema additions (PipelineRun/ProposedItem types + 3 mutations), and auth-gated pipeline images route for crops and source photos.

## What Was Built

### Task 1: Test Scaffolds for Review Service
Created `review.test.ts` with 23 `it.todo()` stubs organized in 4 describe blocks:
- **pipelineRun query** (5 stubs): status/stage, nested items, computed URLs, bounding box, 404
- **acceptProposedItem mutation** (10 stubs): create item, user edits, new category/location, entity_image, metadata, status, return values, not-found, auth
- **rejectProposedItem mutation** (3 stubs): reject, return, not-found
- **acceptAllProposedItems mutation** (5 stubs): batch accept, container ordering, results, skip non-pending, suggested names

### Task 2: GraphQL Schema + Pipeline Images Route
**Schema additions:**
- Enums: `PipelineStatus` (processing/completed/completed_empty/failed), `ProposedItemStatus` (pending/accepted/rejected)
- Types: `BoundingBox`, `PipelineRun` (with proposedItems + sourcePhotoUrl), `ProposedItem` (with thumbnailUrl/displayUrl), `AcceptedItemResult`, `AcceptAllResult`
- Query: `pipelineRun(id: ID!): PipelineRun`
- Mutations: `acceptProposedItem`, `rejectProposedItem`, `acceptAllProposedItems`
- Input: `AcceptProposedItemInput` (name, description, categoryId, newCategoryName, locationId, newLocationName, metadata)
- Scalar: `JSON` with full GraphQLScalarType resolver for parse/serialize

**Pipeline images route:**
- `GET /api/pipeline-images/:pipelineRunId/source/:variant` — serves source photo display/thumbnail
- `GET /api/pipeline-images/:pipelineRunId/crop/:cropIndex/:variant` — serves crop display/thumbnail
- Auth-gated: session cookie + workspace membership check
- Cache-Control: private, max-age=31536000, immutable

**Server registration:** `pipelineImageRoutes` imported and registered in `index.ts` after `ingestRoutes`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Adapted StorageProvider API call**
- **Found during:** Task 2 (pipeline-images route)
- **Issue:** Plan used `storage.read(storageKey)` returning Buffer, but actual StorageProvider interface has `storage.retrieve(storageKey)` returning `{ data, contentType }`
- **Fix:** Used `storage.retrieve()` and destructured `{ data }` from result
- **Files modified:** `itemize-graphql/src/routes/pipeline-images.ts`
- **Commit:** 049217a

**2. [Rule 2 - Missing functionality] Added JSON scalar type**
- **Found during:** Task 2 (schema additions)
- **Issue:** Schema uses `JSON` type for `extractedMetadata` and `userEdits` fields but no `scalar JSON` existed in schema or resolvers
- **Fix:** Added `scalar JSON` to SDL and `GraphQLScalarType` resolver with full serialize/parseValue/parseLiteral support
- **Files modified:** `itemize-graphql/src/graphql/schema.ts`, `itemize-graphql/src/graphql/resolvers.ts`
- **Commit:** 049217a

## Commits

| # | Hash | Message |
|---|------|---------|
| 1 | c162e01 | test(04-00): add review service test scaffolds with 23 it.todo() stubs |
| 2 | 049217a | feat(04-00): add GraphQL schema for review API and pipeline images route |

## Known Stubs

None — this plan creates test stubs (it.todo) by design, not implementation stubs. All it.todo() markers are intentional scaffolding for future plan 04-01 to implement against.

## Self-Check: PASSED

All 5 files verified present. Both commits (c162e01, 049217a) verified in git history.
