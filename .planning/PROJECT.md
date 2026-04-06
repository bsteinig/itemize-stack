# Itemize — Image Ingestion Pipeline

## What This Is

Itemize is a personal inventory management app for tracking physical objects with metadata, categories, locations, and nested containment. This milestone adds an image ingestion pipeline: users photograph items (individually or in groups), and an LLM extracts structured inventory data — names, categories, metadata, locations, and parent-child relationships — for user review and one-click creation.

## Core Value

A single photo turns into fully populated inventory entries — no manual data entry.

## Requirements

### Validated

<!-- Existing capabilities confirmed by codebase analysis -->

- ✓ Item CRUD with metadata, soft deletion, and workspace scoping — existing
- ✓ Category system with custom metadata schemas — existing
- ✓ Location management for physical storage context — existing
- ✓ Item nesting up to 5 levels (parent-child hierarchy) — existing
- ✓ Authentication with Better Auth and session management — existing
- ✓ Multi-workspace support with role-based access — existing
- ✓ GraphQL API with DataLoader optimization — existing
- ✓ Search across items, categories, and locations — existing
- ✓ Entity image support in data model (items, categories, locations) — Phase 1
- ✓ Image storage: cropped thumbnails/segments persisted and associated with created items — Phase 1
- ✓ Image upload (camera capture and file upload) from frontend — Phase 2
- ✓ Backend image processing pipeline (receive, store, segment, extract) — Phase 2
- ✓ Image segmentation to identify individual items in group photos — Phase 3
- ✓ LLM-based structured extraction: name, category, description, metadata fields — Phase 3
- ✓ Category-schema-aware extraction (LLM receives existing category schemas as context) — Phase 3
- ✓ Location inference from photo context, matching existing locations or suggesting new ones — Phase 3
- ✓ One-level parent-child relationship inference (container + contents) — Phase 3
- ✓ New category suggestion when items don't match existing categories — Phase 3

### Active

<!-- New capabilities for the image ingestion pipeline -->

- [ ] Review/confirmation UI showing proposed items before creation
- [ ] User can edit, accept, or reject individual proposed items

### Out of Scope

- Batch/multi-image ingestion in one session — single image per ingestion for v1
- Deep nesting inference (2+ levels) — one level of container-contents only
- Client-side ML/segmentation — backend handles entire pipeline
- Real-time camera stream analysis — capture then upload
- Video ingestion — photos only
- Image editing/annotation in the review UI
- Duplicate detection against existing inventory

## Context

**Existing stack:** Fastify + Mercurius GraphQL backend, React + TanStack Router frontend, PostgreSQL with Drizzle ORM, nginx gateway. All entities belong to a workspace (multi-tenant). Soft deletion pattern throughout.

**New infrastructure needed:** Image storage (likely local filesystem or S3-compatible for v1), vision-capable LLM API integration (provider TBD — optimize for structured output quality), image processing library for segmentation/cropping.

**Data model gap:** No image/asset support exists on entities today. This milestone must introduce image storage as a foundational capability before the ingestion pipeline can associate images with items.

**LLM integration approach:** Structured output (JSON schema). The LLM is a stateless extraction function — backend builds a prompt with the image, existing categories (with metadata schemas), and existing locations. LLM returns typed JSON. Backend validates, frontend displays for review, user confirms.

**POC validated (2026-04-04):** CLI spike in `scripts/image-poc/` confirmed the core pipeline works. Gemini 2.5 Flash with Vercel AI SDK v6, two-pass extraction (identify → metadata), sharp for bounding box cropping. Tested with electronics, tools, and a bookshelf with mixed items (books, decor, lantern). Key findings:
- Multi-item identification is reliable (4-8 items per photo, correct categorization)
- Category matching by ID works well — LLM correctly uses existing category IDs and suggests new categories when nothing fits
- Metadata extraction requires array-based Zod schemas (`z.array({key, value, confidence})`), NOT `z.record()` — Gemini returns empty `{}` for record types
- Location inference from visual context is accurate (office, garage, living room)
- Brand detection works when logos are visible (CRAFTSMAN, Apple)
- Bounding boxes need ~10% padding for good crops
- Prompt must explicitly exclude furniture/shelving/fixtures or LLM identifies drawers as items
- Cost is negligible: ~$0.002/image on paid tier, free tier allows ~125 two-pass extractions/day
- Latency: 10-28s per image (two-pass), acceptable for async pipeline

## Constraints

- **Architecture**: Backend-only processing — frontend uploads image, backend handles segmentation + LLM calls + item creation
- **LLM Provider**: Gemini 2.5 Flash primary (validated in POC), GPT-4o fallback via provider-agnostic Vercel AI SDK
- **Nesting**: One level only for inferred parent-child relationships
- **Images**: Single image per ingestion session
- **Storage**: Need to introduce image storage — thumbnails/crops of segmented items persisted with entities

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Structured output over tool calling | Simpler, more predictable, keeps backend in control of domain logic | ✅ Validated — POC confirmed `generateText` + `Output.object()` works reliably |
| Backend-only pipeline | Keep client simple, centralize expensive operations, easier to optimize | — Pending |
| One-level nesting inference | Reduces complexity while still capturing obvious container relationships | — Pending |
| Single image per session | Simpler UX and pipeline for v1, batch can come later | — Pending |
| Review before creation | Users confirm/edit proposed items — never auto-create without approval | — Pending |
| LLM suggests new categories/locations | More useful extraction, user confirms during review step | ✅ Validated — POC showed LLM correctly suggests "Home Decor", "Fasteners", "Personal Care" etc. |
| Gemini 2.5 Flash as primary LLM | Best cost/quality ratio for vision tasks, native bounding boxes, ~$0.002/image | ✅ Validated — POC confirmed quality, latency (10-28s), negligible cost |
| Two-pass extraction (identify → metadata) | Avoids context explosion; send full category schemas only for matched categories | ✅ Validated — POC showed reliable metadata extraction with focused context |
| Array-based Zod schemas for metadata | Gemini returns empty `{}` for `z.record()` with complex value types | ✅ Validated — `z.array({key, value, confidence})` works, `z.record()` does not |
| Explicit item-filtering in prompts | LLM identifies furniture/fixtures as items without guidance | ✅ Validated — prompt must say "portable objects only, NOT furniture/shelving" |
| 10% padding on bounding box crops | Raw LLM bounding boxes clip item edges | ✅ Validated — padding produces better thumbnails |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd-transition`):
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone** (via `/gsd-complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-04-06 after Phase 4 completion — Review UI for item creation complete (REVW-01–05, PIPE-01 validated)*
