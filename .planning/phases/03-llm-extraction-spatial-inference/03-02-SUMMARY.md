---
phase: 03-llm-extraction-spatial-inference
plan: 02
title: "LLM Extraction Service & Pipeline Integration"
subsystem: extraction-pipeline
tags: [llm, extraction, pipeline, gemini, two-pass, retry]
dependency_graph:
  requires: [03-00, 03-01]
  provides: [llm-service, extended-pipeline]
  affects: [pipeline-runs-repo, extraction-tests, pipeline-tests]
tech_stack:
  added: []
  patterns: [two-pass-llm-extraction, retry-with-simplification, parent-child-resolution-by-name]
key_files:
  created:
    - itemize-graphql/src/services/extraction/llm-service.ts
  modified:
    - itemize-graphql/src/services/pipeline/ingest-pipeline.ts
    - itemize-graphql/src/repo/pipeline-runs.ts
    - itemize-graphql/tests/unit/services/extraction.test.ts
    - itemize-graphql/tests/unit/services/pipeline.test.ts
decisions:
  - "Used mediaType (not mimeType) for AI SDK ImagePart — SDK v6 renamed property"
  - "Prefixed unused params with underscore (_locationContext, _workspaceId) per project convention"
  - "Mocked LLM service + dependencies in pipeline tests to avoid real API calls"
metrics:
  duration: 34min
  completed: "2026-04-05T22:10:00Z"
  tasks_completed: 2
  tasks_total: 2
  files_created: 1
  files_modified: 4
---

# Phase 03 Plan 02: LLM Extraction Service & Pipeline Integration Summary

Two-pass LLM extraction service (Gemini 2.5 Flash via Vercel AI SDK v6) with retry logic, integrated into 7-stage ingest pipeline: validate → store → variants → identify → crop → extract → persist.

## What Was Built

### Task 1: LLM Extraction Service — Two-Pass with Retry (TDD)

Created `llm-service.ts` implementing the core intelligence layer:

- **runPass1**: Identifies items in a photo with names, descriptions, categories (existing or suggested), bounding boxes, confidence scores, and container flags via Gemini 2.5 Flash structured output
- **runPass2**: Extracts per-item metadata, locations (existing or suggested), and parent-child relationships using category-specific metadata schemas
- **runPass1WithRetry / runPass2WithRetry**: D-16 retry pattern — one retry with simplified context (stripped descriptions) on LLM API errors
- **estimateCost**: Calculates cost estimate from token usage at Gemini pricing ($0.15/1M input, $0.60/1M output)
- System prompts explicitly exclude furniture/fixtures/shelving per POC validation
- Uses `result.output` (not deprecated `experimental_output`), correct `inputTokens`/`outputTokens` properties
- Uses `Output.object({ schema })` for structured output

11 new tests added covering: 3-item extraction, 0-item handling, metadata extraction with locations/parents, retry on failure, double-failure propagation, usage tracking, cost calculation.

### Task 2: Pipeline Extension and Pipeline Runs Repo Update

Extended `ingest-pipeline.ts` from 3 stages to 7 stages:

1. **validating** → validate image format via Sharp
2. **storing_original** → store raw image (PIPE-03 recovery)
3. **generating_variants** → WebP variants (original + thumbnail + display)
4. **identifying_items** → LLM Pass 1 with retry (EXTR-01)
5. **cropping_items** → Bounding box crops with 10% padding (D-10)
6. **extracting_metadata** → LLM Pass 2 with retry (EXTR-05, SPAT-01)
7. **persisting_results** → Merge Pass 1 + Pass 2 + crops → proposed_items

Key behaviors:
- **completed_empty** status when zero items found (D-15) — not an error
- **LLM tracking**: total tokens, cost estimate, and latency stored on pipeline_runs (D-18)
- **Parent-child resolution**: by name matching across proposed items (SPAT-03)
- **Category/location references**: existing ID or suggested name for new entities
- Updated `pipeline-runs.ts` repo to accept `llmTokensUsed`, `llmCostEstimate`, `llmLatencyMs`
- Pipeline tests updated with mocks for LLM service, context builder, crop service, proposed items

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed ImagePart property name: mediaType not mimeType**
- **Found during:** Task 1 implementation
- **Issue:** AI SDK v6 uses `mediaType` property on ImagePart, not `mimeType`
- **Fix:** Changed `{ type: 'image', image: imageBuffer, mimeType }` to `{ type: 'image', image: imageBuffer, mediaType: mimeType }`
- **Files modified:** itemize-graphql/src/services/extraction/llm-service.ts
- **Commit:** 3513546

**2. [Rule 1 - Bug] Fixed unused parameter warnings per project convention**
- **Found during:** Task 1 type checking
- **Issue:** `locationContext` in runPass1 and `workspaceId` in runPass2 declared but not read directly
- **Fix:** Prefixed with underscore per project convention: `_locationContext`, `_workspaceId`
- **Files modified:** itemize-graphql/src/services/extraction/llm-service.ts
- **Commit:** fd9dce9

**3. [Rule 3 - Blocking] Added mocks to pipeline tests for new extraction dependencies**
- **Found during:** Task 2 verification
- **Issue:** Existing pipeline tests failed because the extended pipeline calls LLM service, context builder, crop service, and proposed items repo
- **Fix:** Added vi.mock() for all 4 modules in pipeline.test.ts with appropriate mock return values
- **Files modified:** itemize-graphql/tests/unit/services/pipeline.test.ts
- **Commit:** fd9dce9

## Decisions Made

1. **mediaType vs mimeType**: AI SDK v6 ImagePart uses `mediaType` property — adapted from plan's `mimeType` to match actual type definition
2. **Underscore prefix for unused params**: `runPass1` accepts `locationContext` and `runPass2` accepts `workspaceId` for interface consistency with retry wrappers, but they're unused in the function bodies — prefixed with `_` per project convention
3. **Pipeline test mocking strategy**: Mocked all extraction dependencies at module level in pipeline tests rather than setting up real LLM/DB calls — keeps tests fast and deterministic

## Test Results

| Suite | Tests | Status |
|-------|-------|--------|
| extraction.test.ts | 25 (14 schema + 11 LLM) | ✅ All pass |
| pipeline.test.ts | 10 | ✅ All pass |
| context-builder.test.ts | 8 | ✅ All pass |
| crop-service.test.ts | 6 | ✅ All pass |
| proposed-items.test.ts | 10 | ✅ All pass |
| **Total** | **59** | ✅ **All pass** |

## Commits

| Hash | Type | Description |
|------|------|-------------|
| a904098 | test | Add failing tests for LLM extraction service (RED) |
| 3513546 | feat | Implement LLM extraction service with two-pass and retry (GREEN) |
| fd9dce9 | feat | Extend pipeline with LLM extraction stages and update pipeline-runs repo |

## Known Stubs

None — all data flows are wired end-to-end.

## Self-Check: PASSED

All files exist, all commits verified, all 59 phase tests passing, TypeScript compiles cleanly.
