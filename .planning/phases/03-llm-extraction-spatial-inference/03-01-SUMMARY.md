---
phase: 03-llm-extraction-spatial-inference
plan: 01
title: "Core Extraction Modules"
subsystem: itemize-graphql
tags: [extraction, zod-schemas, context-builder, crop-service, proposed-items, tdd]
dependency_graph:
  requires: [03-00]
  provides: [extraction-types, zod-schemas, context-builder, crop-service, proposed-items-repo]
  affects: [03-02]
tech_stack:
  added: []
  patterns: [tdd-red-green, in-memory-storage-mock, visual-type-filtering]
key_files:
  created:
    - itemize-graphql/src/services/extraction/types.ts
    - itemize-graphql/src/services/extraction/schemas.ts
    - itemize-graphql/src/services/extraction/context-builder.ts
    - itemize-graphql/src/services/extraction/crop-service.ts
    - itemize-graphql/src/repo/proposed-items.ts
    - itemize-graphql/tests/unit/services/extraction.test.ts
    - itemize-graphql/tests/unit/services/context-builder.test.ts
    - itemize-graphql/tests/unit/services/crop-service.test.ts
    - itemize-graphql/tests/unit/repo/proposed-items.test.ts
  modified: []
decisions:
  - "Zod schemas use z.array(metadataFieldSchema) not z.record() per POC validation"
  - "Context builder VISUAL_TYPES set filters to string/number/boolean/select/multi-select per D-09"
  - "Crop service applies 10% padding per D-14 with clamping to image bounds"
  - "JSONB columns stored as JSON.stringify() strings — SQLite test compatibility handled via JSON.parse()"
metrics:
  duration: "42min"
  completed: "2026-04-05T21:33:39Z"
  tasks_completed: 2
  tasks_total: 2
  tests_added: 38
  tests_passing: 38
---

# Phase 03 Plan 01: Core Extraction Modules Summary

Extraction types, Zod schemas for LLM structured output (pass1/pass2), context builder formatting workspace data for prompts with visual-type filtering, Sharp crop service with 10% padding and variant storage, and proposed-items CRUD repo with JSONB metadata and status lifecycle.

## Tasks Completed

### Task 1: Extraction Types, Zod Schemas, and Context Builder (TDD)

**Commits:**
- `a52ea9e` — test(03-01): add failing tests for extraction schemas and context builder (RED)
- `2517b7f` — feat(03-01): extraction types, Zod schemas, and context builder (GREEN)

**What was built:**
- `types.ts` — TypeScript types: IdentifiedItem, ExtractedItemMetadata, Pass1Result, Pass2Result, CropResult, BoundingBox, EntityReference
- `schemas.ts` — Zod schemas: pass1OutputSchema, pass2OutputSchema, entityReferenceSchema, boundingBoxSchema, metadataFieldSchema. Uses z.array() for metadata (not z.record() per POC findings)
- `context-builder.ts` — Three functions: buildCategoryContext, buildLocationContext, buildMetadataContext. Queries real workspace data from repo layer. Filters non-visual metadata types (date, json, user) per D-09. Includes select option labels for select/multi-select fields
- 22 tests (8 context-builder + 14 schema validation)

### Task 2: Crop Service and Proposed Items Repository (TDD)

**Commits:**
- `ab97d64` — test(03-01): add failing tests for crop service and proposed items repo (RED)
- `b0d5589` — feat(03-01): crop service and proposed items repository (GREEN)

**What was built:**
- `crop-service.ts` — cropAndStoreItems: accepts IdentifiedItem[], Buffer, storageKeyPrefix, StorageProvider. Applies 10% padding (D-14), generates thumbnail+display variants via processImageVariants (D-12), stores under `{prefix}/crops/{index}/{variant}.webp` (D-11), skips tiny crops (<10px), handles EXIF rotation via .rotate()
- `proposed-items.ts` — CRUD: createProposedItem, createProposedItemsBulk, findProposedItemsByPipelineRunId (ordered by sortOrder), findProposedItemById, updateProposedItemStatus, updateProposedItem. Uses normalizeTimestamps pattern from existing repos
- 16 tests (6 crop + 10 proposed items)

## Verification Results

| Check | Result |
|-------|--------|
| `npx tsc --noEmit` | ✅ Passed — all files compile cleanly |
| `npx vitest run` (4 test files) | ✅ 38/38 tests pass |
| `grep -c 'it.todo'` (3 test files) | ✅ All show 0 |

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed crop-service test passing Map as StorageProvider**
- **Found during:** Task 2
- **Issue:** First crop test passed `storedFiles` (Map) directly as storage arg instead of a proper StorageProvider object
- **Fix:** Replaced with explicit storage object matching StorageProvider interface
- **Files modified:** tests/unit/services/crop-service.test.ts
- **Commit:** b0d5589

**2. [Rule 3 - Blocking] Test stub files not created by 03-00**
- **Found during:** Task 1 start
- **Issue:** Plan references converting it.todo() stubs from 03-00, but 03-00 was executing in parallel and hadn't created test files yet
- **Fix:** Created full tests from scratch based on behavior specs in the plan
- **Files created:** All 4 test files
- **Commits:** a52ea9e, ab97d64

## Known Stubs

None — all functions are fully implemented with real database queries and Sharp image processing.
