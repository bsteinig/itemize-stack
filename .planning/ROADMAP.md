# Roadmap: Itemize — Image Ingestion Pipeline

## Overview

This milestone transforms Itemize from a manual-entry inventory app into a photo-powered one. The journey starts with foundational image storage (entities can have images), builds the upload and pipeline architecture (images flow in reliably), adds the LLM intelligence layer (photos become structured proposals), and culminates in the review UI that lets users confirm items into their inventory. Each phase delivers a testable capability that the next phase builds on.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [ ] **Phase 1: Image Storage Foundation** - Entities can have associated images that are stored, served, and displayed
- [ ] **Phase 2: Upload & Pipeline Architecture** - Users can upload images and the system processes them through a staged pipeline
- [ ] **Phase 3: LLM Extraction & Spatial Inference** - The system extracts structured inventory data from photos using vision LLMs
- [ ] **Phase 4: Review UI & Item Creation** - Users review, edit, and confirm AI-proposed items through an efficient triage interface

## Phase Details

### Phase 1: Image Storage Foundation
**Goal**: Entities in the inventory (items, categories, locations) can have associated images that are stored, served via URLs, and displayed in existing views
**Depends on**: Nothing (first phase)
**Requirements**: IMGS-01, IMGS-02, IMGS-03, IMGS-04
**Success Criteria** (what must be TRUE):
  1. User can see images displayed on items in both inventory list and detail views
  2. Images load via served URLs that are CDN-ready (not direct filesystem paths)
  3. System can store and associate images with items, categories, and locations as distinct entities
**Plans:** 3 plans

Plans:
- [x] 01-00-PLAN.md — Wave 0: Test scaffolds for image processing, entity-images repo, and image serving route
- [x] 01-01-PLAN.md — Backend data layer: DB schema, storage abstraction, image processing, entity-images repository
- [x] 01-02-PLAN.md — API layer + frontend: DataLoader, GraphQL, auth-gated serving route, EntityMetadataCard image display

### Phase 2: Upload & Pipeline Architecture
**Goal**: Users can get images into the system via camera or file upload, and the backend processes them through a robust staged pipeline with failure recovery
**Depends on**: Phase 1
**Requirements**: UPLD-01, UPLD-02, UPLD-03, UPLD-04, UPLD-05, PIPE-02, PIPE-03
**Success Criteria** (what must be TRUE):
  1. User can capture a photo via device camera or select an image file and see a preview before submitting
  2. User sees progress feedback during image upload
  3. System validates image format (JPEG, PNG, WebP, HEIC) and size, rejecting unsupported files with clear error messages
  4. Backend pipeline processes images through staged steps, persisting intermediate state so failures don't require full re-upload
**Plans**: 3 plans

Plans:
- [x] 02-00-PLAN.md — Wave 0: Test scaffolds for ingest route, pipeline service, and upload utility
- [x] 02-01-PLAN.md — Backend: pipeline_runs schema, ingest pipeline service, POST /api/ingest route
- [x] 02-02-PLAN.md — Frontend: /ingest page with upload zone, preview, progress, and error handling

### Phase 3: LLM Extraction & Spatial Inference
**Goal**: The system intelligently extracts structured inventory data from uploaded photos — identifying multiple items, categorizing them against workspace context, populating metadata, and inferring spatial relationships
**Depends on**: Phase 2
**Requirements**: EXTR-01, EXTR-02, EXTR-03, EXTR-04, EXTR-05, EXTR-06, EXTR-07, SPAT-01, SPAT-02, SPAT-03
**Success Criteria** (what must be TRUE):
  1. System identifies multiple items in a group photo and extracts name, category, and description for each
  2. Extracted categories match existing workspace categories, with new categories suggested when no match fits
  3. System populates metadata fields based on matched category schemas, with per-field confidence scores
  4. System infers item locations from photo context (matching existing or suggesting new) and identifies one-level parent-child relationships
**Plans**: 3 plans

Plans:
- [x] 03-00-PLAN.md — Wave 0: Dependencies, proposed_items schema, migration, pipeline types, test scaffolds
- [x] 03-01-PLAN.md — Extraction types, Zod schemas, context builder, crop service, proposed-items repo
- [x] 03-02-PLAN.md — LLM service (two-pass + retry), pipeline integration, pipeline-runs repo update

### Phase 4: Review UI & Item Creation
**Goal**: Users can review, edit, and confirm AI-proposed items through a fast card-based triage interface that creates real inventory entries — the UX that makes the entire pipeline valuable
**Depends on**: Phase 3
**Requirements**: REVW-01, REVW-02, REVW-03, REVW-04, REVW-05, PIPE-01
**Success Criteria** (what must be TRUE):
  1. User sees all proposed items with cropped thumbnails and visual mapping to their region in the original photo
  2. User can inline-edit any extracted field (name, category, description, metadata, location) before accepting
  3. User can accept or reject individual items, or batch-accept all at once
  4. User sees pipeline progress from upload through segmentation and extraction to review-ready state
  5. Accepted items appear in the inventory as fully populated entries with associated images
**Plans**: 4 plans

Plans:
- [x] 04-00-PLAN.md — Wave 0: Test scaffolds, GraphQL schema additions, pipeline images route
- [ ] 04-01-PLAN.md — Backend resolvers (review service), frontend data hooks + invalidation registry
- [x] 04-02-PLAN.md — Pipeline stepper component + ingest page modifications (PIPE-01)
- [ ] 04-03-PLAN.md — Complete review page UI (route, cards, overlay, fields, combobox, accept/reject flow)

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Image Storage Foundation | 0/? | Not started | - |
| 2. Upload & Pipeline Architecture | 0/? | Not started | - |
| 3. LLM Extraction & Spatial Inference | 0/? | Not started | - |
| 4. Review UI & Item Creation | 0/? | Not started | - |
