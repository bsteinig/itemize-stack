---
status: complete
phase: 03-llm-extraction-spatial-inference
source: [03-00-SUMMARY.md, 03-01-SUMMARY.md, 03-02-SUMMARY.md]
started: 2026-04-05T23:44:38Z
updated: 2026-04-05T23:56:00Z
---

## Current Test

[testing complete]

## Tests

### 1. Cold Start Smoke Test
expected: Kill any running dev server. Run `./dev.sh` from repo root. Server boots without errors, the new migration applies (proposed_items table + pipeline_runs LLM columns), and basic API calls work.
result: pass

### 2. GOOGLE_API_KEY Configuration
expected: Add GOOGLE_API_KEY to `itemize-graphql/.env`. Server continues running without restart needed — the key is read at LLM call time, not at startup.
result: pass

### 3. End-to-End Photo Extraction
expected: Navigate to /ingest in the app. Upload a photo of multiple objects (e.g., items on a desk or shelf). The upload completes, pipeline processes through all 7 stages, and returns a success response with proposed items count > 0.
result: pass

### 4. Proposed Items Quality
expected: After extraction, proposed items in the DB have reasonable names, descriptions, category references, confidence scores (0-1), and bounding_box JSONB with x/y/width/height values.
result: pass

### 5. Crop Thumbnails Generated
expected: After extraction, check the storage directory for crop files at `data/images/{workspace}/ingest/{pipelineId}/crops/`. Each proposed item should have thumbnail and display variant WebP files.
result: pass

### 6. Location Inference
expected: At least one proposed item has a location reference (locationId pointing to an existing location, or suggestedLocationName with a plausible location like "office", "garage", etc.). Items from photos without clear location context may have null — that's acceptable.
result: pass

### 7. LLM Cost & Token Tracking
expected: After extraction, query `SELECT llm_tokens_used, llm_cost_estimate, llm_latency_ms FROM pipeline_runs WHERE id = '<id>'`. All three columns should have non-null values. Tokens should be ~4K-8K, cost ~$0.001-0.005, latency ~10-30 seconds.
result: pass

### 8. Zero Items Photo
expected: Upload a photo with no portable items (e.g., a blank wall, ceiling, or empty table). Pipeline should complete with `completed_empty` status (not error). The response indicates zero items found.
result: pass

## Summary

total: 8
passed: 8
issues: 0
pending: 0
skipped: 0
blocked: 0

## Gaps

[none yet]
