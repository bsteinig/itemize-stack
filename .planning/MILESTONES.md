# Milestones

## v1.0 Image Ingestion Pipeline (Shipped: 2026-04-06)

**Phases completed:** 4 phases, 13 plans, 27 tasks

**Key accomplishments:**

- 23 it.todo() behavior markers across 3 Vitest test files establishing the test contract for image processing, entity images repository, and image serving route
- entityImages Drizzle schema with Sharp-based WebP variant generation, StorageProvider abstraction, and entity-images CRUD repository — 17 passing tests
- DataLoader + GraphQL EntityImage type with auth-gated /api/images/:id/:variant serving route and EntityMetadataCard primary image display — 20 passing tests
- One-liner:
- POST /api/ingest endpoint with multipart upload, Sharp validation, pipeline state tracking in pipelineRuns table, and raw-first storage for recovery
- XHR upload utility with progress tracking, /ingest page with camera capture, file picker, drag-and-drop, image preview with remove/replace, upload progress percentage, pipeline processing status, and error handling with retry
- AI SDK installed, proposed_items table with JSONB columns for LLM output, pipeline_runs extended with LLM tracking, and extraction pipeline stages added
- Commits:
- 1. [Rule 1 - Bug] Fixed ImagePart property name: mediaType not mimeType
- One-liner:
- RED:
- 4-step horizontal progress stepper (Uploading → Analyzing → Extracting → Ready) replaces spinner during pipeline processing, with 1.5s success flash and auto-redirect to review page
- Complete review page with source photo SVG overlay, editable proposed item cards, category/location combobox with LLM suggestions, accept/reject with 5s undo toasts, and sticky Accept All bar

---
