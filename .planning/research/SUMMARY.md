# Project Research Summary

**Project:** Itemize — Image Ingestion Milestone
**Domain:** Image-to-structured-data LLM extraction for personal inventory management
**Researched:** 2025-07-15 to 2025-07-18
**POC Validated:** 2026-04-04
**Confidence:** HIGH — validated by working POC

## POC Validation Results (2026-04-04)

A CLI spike (`scripts/image-poc/`) validated the core research recommendations against real photos. Three test scenarios: desk electronics (4 items), workshop tools (7 items), and a bookshelf with mixed decor/books (8 items).

**What the research got right:**
- ✅ Gemini 2.5 Flash is the right primary model — quality, cost, and bounding box support all confirmed
- ✅ Vercel AI SDK v6 `generateText` + `Output.object()` works for structured vision extraction
- ✅ Two-pass extraction avoids context explosion — lightweight pass 1, focused pass 2
- ✅ ID-based entity matching works — LLM returns existing category/location IDs reliably
- ✅ New category/location suggestion works — LLM suggests "Home Decor", "Fasteners", etc. when no match
- ✅ sharp handles EXIF rotation and bounding box cropping well
- ✅ Cost is negligible (~$0.002/image paid, free tier sufficient for testing)

**What the research got wrong or missed:**
- ⚠️ `z.record()` with complex value schemas fails with Gemini — returns empty `{}`. Must use `z.array({key, value, confidence})` instead. This is a critical implementation detail not covered in research.
- ⚠️ Model name `gemini-2.5-flash-preview-05-20` from research is deprecated. Current model: `gemini-2.5-flash`
- ⚠️ Prompts must explicitly exclude furniture/fixtures/shelving or LLM identifies drawers as items. Research mentioned "ambiguous segmentation granularity" but not this specific failure mode.
- ⚠️ Bounding boxes need ~10% padding — raw crops clip item edges. Research didn't cover this.
- ℹ️ Research estimated ~$0.15/1M input tokens; actual paid pricing is $0.30/1M input, $2.50/1M output (still cheap)

**Performance baselines (from POC):**
| Metric | Value |
|--------|-------|
| Items per image | 4-8 (tested) |
| Latency (two-pass) | 10-28s |
| Tokens per image | 4K-7.6K |
| Cost per image (paid) | ~$0.002 |
| Category matching accuracy | High (correct ID selection with 9 fixtures) |
| Metadata fill rate | ~60-80% of visual fields populated |
| Bounding box quality | Good with 10% padding |

## Executive Summary

The image ingestion pipeline converts photos of physical items into structured inventory records using modern vision LLMs. Research reveals this is a **solved architectural pattern** with well-established best practices: REST upload, asynchronous processing, LLM-based extraction with structured output, and mandatory user review. The recommended approach uses **Vercel AI SDK with Gemini 2.5 Flash** as primary model (10-15x cheaper than GPT-4o with native bounding box support), stores images on local filesystem with an abstraction layer for future S3 migration, and integrates as a new vertical slice alongside existing GraphQL CRUD operations.

The critical success factor is the **review UI** — it must be faster than manual entry or the feature has negative value. Card-based triage (not repurposed CRUD forms) with one-click accept/reject is mandatory. The second critical factor is **avoiding LLM over-engineering**: modern vision models can identify and extract multiple items from a single photo without requiring separate segmentation models (SAM/YOLO). Start simple with LLM-only extraction; only add segmentation if testing proves it necessary.

Key risks include prompt context explosion (sending all category schemas degrades output quality), entity resolution gaps (LLM returns "Electronics" but workspace has "Electronic Devices"), and schema hallucination (LLM invents serial numbers not visible in photos). All are preventable with proper architecture: two-pass extraction (identify → extract metadata for matched categories only), explicit ID-based entity matching, and schema design that marks non-visual fields as optional. The foundation phase must implement these patterns correctly — retrofitting staged failure handling or entity resolution onto a monolithic pipeline is effectively a rewrite.

## Key Findings

### Recommended Stack

**Core decision:** Vercel AI SDK (`ai` v6) provides provider-agnostic LLM integration with Zod-native structured output. **Critical API change:** v6 deprecates `generateObject` in favor of `generateText` with `Output.object({ schema })`. The project already uses Zod 4 pervasively; AI SDK leverages existing validation schemas directly.

**Core technologies:**
- **`ai` (6.0.145)**: LLM abstraction with `generateText` + `Output.object()` for structured vision extraction — provider swap is one line, automatic retries on validation failures
- **`@ai-sdk/google` (3.0.57)**: Gemini 2.5 Flash primary provider — native bounding box support, 10-15x cheaper than GPT-4o (~$0.15/1M tokens vs. ~$2.50/1M)
- **`@ai-sdk/openai` (3.0.50)**: GPT-4o fallback provider — zero-cost addition due to provider-agnostic design, swap with one line if Gemini quality insufficient
- **`sharp` (0.34.5)**: Node.js image processing (resize, crop, thumbnail, EXIF handling) — 4-5x faster than alternatives, handles EXIF rotation automatically
- **Local filesystem + Docker volume**: V1 image storage via Node.js `fs/promises` — simplest solution for single-server deployment, served through existing nginx gateway, abstraction layer enables zero-code S3 migration later
- **`@fastify/multipart` (9.4.0)**: Already installed (9.3.0) for workspace transfer feature — handles image uploads with streaming, no new dependency

**Why NOT alternatives:**
- Raw OpenAI/Google SDKs: Provider lock-in, manual JSON schema construction, no automatic validation/retry
- Claude models: No native bounding box output — cannot return spatial coordinates for segmentation
- SAM/YOLO segmentation models: Requires Python sidecar or ONNX runtime, GPU for speed, massive model files — over-engineered when vision LLM handles it
- S3/MinIO for v1: Extra container, ~1.5MB SDK deps, presigned URL complexity — filesystem + Docker volume sufficient for single-server personal app

**Version compatibility confirmed:**
- AI SDK 6.0.145 peer dependency `zod ^4.1.8` matches project's `^4.1.12` ✅
- sharp 0.34.5 requires Node.js 18.17.0+ (project has 18+) ✅
- All dependencies compatible with existing stack

### Expected Features

**Must have (table stakes):**
- **Camera capture (mobile) + file upload** — users on mobile default to camera; desktop users to file picker
- **Multi-item identification from group photo** — inevitably users photograph shelves/drawers, not just individual items
- **Name, category, description extraction** — core structured output per item
- **Category matching from existing workspace categories** — LLM maps to user's taxonomy
- **Metadata field population based on category schema** — strongest differentiator; most inventory apps only extract name + category
- **Review/confirmation UI with edit capability** — mandatory user review before creation prevents trust issues
- **Cropped thumbnails stored with items** — users expect to see images after creation
- **Per-item accept/reject** — allow accepting 4 good items while editing 1 problem item

**Should have (competitive):**
- **Location inference from photo context** — suggest "Kitchen" if items match kitchen categories
- **New category/location suggestion** — LLM proposes, user confirms during review
- **Parent-child relationship inference** — one level (container → contents visible in photo)
- **Processing progress indicator** — "Analyzing photo..." → "Identifying items..." → "Ready for review"
- **Confidence indicators per field** — show which extractions the LLM was certain about

**Defer to v2:**
- Duplicate detection (fuzzy matching against existing items) — high complexity
- EXIF GPS for location inference — low confidence, most users disable GPS on photos
- Extraction history / undo / re-process — nice-to-have polish
- Batch multi-image processing — adds significant pipeline state management complexity
- Image quality warnings (blurry, dark) — marginal value

**Anti-features (deliberately NOT build):**
- Real-time camera stream analysis — massively complex, battery-draining, poor mobile UX
- Barcode/QR scanning — different problem domain, separate feature if needed
- Automatic background ingestion (no review) — users explicitly want review-before-creation
- Client-side ML models — adds bundle size, inconsistent across devices, backend processing simpler

### Architecture Approach

The pipeline integrates as a **new vertical slice** with two new concerns: file I/O (image upload/storage) and external API calls (LLM). Architecture mirrors the existing `workspace-transfer` pattern: **REST for file operations, GraphQL for data operations.**

**Major components:**
1. **Upload Route** (`src/routes/ingest.ts`) — REST endpoint receives multipart image, authenticates via Better Auth, kicks off pipeline
2. **Ingestion Service** (`src/services/ingestion/pipeline.ts`) — orchestrates upload → segment → extract → save stages, manages session state
3. **File Storage Service** (`src/services/storage/`) — abstraction layer stores/retrieves images (filesystem v1, S3 future), generates URLs
4. **LLM Service** (`src/services/ingestion/llm.ts`) — builds prompt with image + workspace context, calls vision LLM, validates Zod output
5. **Ingestion Repo** (`src/repo/ingestion.ts`) — CRUD for ingestion sessions and proposed items (new DB tables)
6. **Ingestion Resolvers** (GraphQL) — queries/mutations for review UI to load proposed items, accept/edit/reject per item
7. **Review UI** (`itemize-web/src/components/ingestion/`) — card-based triage interface (not repurposed CRUD form)
8. **Entity Image Support** — new `entity_images` table, associations with items/categories/locations

**Key patterns to follow:**
- **Service-layer pipeline** — complex multi-step operations live in `src/services/`, not resolvers (workspace-transfer precedent)
- **REST + GraphQL split** — `POST /api/ingest/upload` for multipart, GraphQL for review/CRUD
- **Zod validation for LLM output** — treat LLM responses as untrusted external input, validate before storing
- **Context injection** — load workspace categories (with metadata schemas) and locations, include in LLM prompt for intelligent matching
- **Staged state machine** — persist intermediate results: `uploaded → processing → extracted → ready_for_review → completed`

**Data flow:**
1. Upload: User captures image → REST endpoint saves to storage → creates session record
2. Process: Segmentation identifies items → LLM extracts structured data per item → validates with Zod → saves proposed items
3. Review: GraphQL loads proposed items → UI shows card-based triage → user accepts/edits/rejects per item
4. Create: Accepted items created via **existing repos** (validation, DataLoaders, workspace scoping, audit trails all apply)

**Integration points:**
- Final item creation goes through existing `createItem`, `createCategory`, `createLocation` mutations — reuses all existing business logic
- New `entity_images` table decouples image storage from existing `asset`/`assetType` string fields (emoji/icons)
- nginx gateway already routes `/api/*` to backend, `client_max_body_size 100M` supports uploads
- Add nginx location block for `/images/` to serve stored files with caching headers

### Critical Pitfalls

1. **Over-Engineering Image Segmentation** — Teams add SAM/YOLO before testing what raw vision LLM can do. Modern vision models identify multiple objects in a single image without pixel-level segmentation. **Prevention:** Start LLM-only; use bounding boxes from LLM output to crop *after* extraction if thumbnails needed. Only add dedicated segmentation if LLM consistently fails on real test photos.

2. **Prompt Context Explosion** — Sending ALL categories with ALL metadata definitions burns tokens, hits context limits, and degrades quality. LLMs hallucinate matches when overwhelmed. **Prevention:** Two-pass extraction — pass 1 identifies items with lightweight category list, pass 2 extracts metadata using only matched category's schema. Cap context to 10-15 most-used categories.

3. **LLM Output ↔ Entity Resolution Gap** — LLM returns "Electronics" but workspace has "Electronic Devices." No resolution layer causes hard failures or silent wrong matches. **Prevention:** Provide entities with IDs in prompt (`{ id: "cat_123", name: "..." }`), instruct LLM to return IDs. Backend fuzzy matches when LLM returns names. Support explicit `{ existingId: "cat_123" } | { suggested: "New Name" }` union type.

4. **Single Atomic Pipeline Without Staged Failure** — One long async function loses all progress on any failure. LLM timeout? Start over. **Prevention:** Pipeline state machine with persisted stages. Store intermediate results. Idempotent retry per stage. Partial success handling (present 4 good items, flag 1 for manual completion).

5. **Review UI Slower Than Manual Entry** — If reviewing a proposed item takes longer than creating manually, feature has negative value. Repurposed CRUD forms are wrong for triage. **Prevention:** Card-based triage with one-click accept, inline quick-edit, batch actions. Design for glance-confirm-move-on, not form navigation.

6. **Schema Hallucination From Complex JSON** — Asking for serial numbers, purchase dates, weight — LLM fabricates plausible values not in the photo. **Prevention:** Only include visually-extractable fields in prompt (brand, color vs. serial number, purchase date). Prefer omission over guessing. Mark LLM-sourced values in UI. Request confidence scores, filter low-confidence fields.

7. **Ambiguous Segmentation Granularity** — Toolbox with tools inside: 1 item or parent + children? User intent problem, not CV problem. **Prevention:** Default to moderate granularity with parent-child. Review UI supports merge/split. Optionally prompt for intent ("Individual items" vs. "Items in container") before processing.

**Technical debt to avoid:**
- Hardcoded LLM provider everywhere — wrap in abstraction from day one (switching provider requires one config change, not pipeline code changes)
- Inline prompt strings — extract to versioned templates immediately (prompt changes should not require code deploys)
- No token/cost tracking — log tokens per request from day one (avoid surprise API bills)
- EXIF orientation handling — use `sharp(buffer).rotate()` to apply EXIF auto-orientation (iOS/Android encode orientation differently)

## Implications for Roadmap

Based on research, suggested phase structure reflects **strict dependency ordering** and **critical UX sequencing**:

### Phase 1: Foundation & Storage Infrastructure
**Rationale:** Image storage is foundational — needed by pipeline AND useful independently. Items/categories/locations gain image capability regardless of ingestion. Must build storage abstraction correctly from start (filesystem-to-S3 swap later).

**Delivers:**
- `entity_images` table with associations to items/categories/locations
- File storage service with interface (`store`, `getUrl`, `delete`) + local filesystem implementation
- Docker volume for persistent storage
- nginx location block for serving images
- Image display components for existing entities

**Addresses:** Foundation for all image features, not just ingestion
**Avoids:** Pitfall "storing images in PostgreSQL" (Anti-pattern 3)

### Phase 2: Upload & Pipeline Architecture
**Rationale:** Validate upload → store → retrieve cycle before adding LLM complexity. Establish pipeline state machine architecture now (retrofitting state management is a rewrite).

**Delivers:**
- REST upload endpoint (`POST /api/ingest/upload`) following workspace-transfer pattern
- `ingestion_sessions` and `proposed_items` database tables
- Pipeline orchestrator with staged state machine
- Image preprocessing (resize, EXIF orientation, validation)
- LLM service interface with provider abstraction

**Uses:** `@fastify/multipart` (existing), `sharp`, filesystem storage
**Avoids:** Pitfall 4 (single atomic pipeline), Anti-pattern 2 (synchronous pipeline in request handler)

### Phase 3: LLM Integration & Extraction
**Rationale:** Core intelligence layer — most complexity and unknowns here. Two-pass architecture and entity resolution must be designed correctly from start.

**Delivers:**
- AI SDK integration (`ai`, `@ai-sdk/google`, `@ai-sdk/openai`)
- Prompt templates with two-pass architecture (identify → extract metadata)
- Context builder (loads workspace categories/locations with bounded context)
- Entity resolution layer (ID matching, fuzzy name matching, "new" suggestion handling)
- Zod validation for structured LLM output
- Bounding box extraction (optional: crop generation)

**Uses:** Gemini 2.5 Flash primary, GPT-4o fallback
**Implements:** LLM Service component
**Avoids:** Pitfall 1 (over-engineering segmentation), Pitfall 2 (context explosion), Pitfall 3 (entity resolution gap), Pitfall 6 (schema hallucination)

### Phase 4: Review UI & Item Creation
**Rationale:** Make-or-break UX phase. Pipeline is worthless if review is painful. Purpose-built triage interface, not CRUD form repurposing.

**Delivers:**
- GraphQL queries/mutations for ingestion sessions
- Card-based review UI with image preview
- Inline quick-edit for name/category/location/metadata
- Per-item accept/reject/skip actions
- Batch actions (accept all, reject all)
- Confidence indicators on fields
- Item creation via existing repos (reuses all validation/scoping/audit logic)

**Uses:** Existing GraphQL stack, TanStack Query, Radix UI
**Implements:** Review UI component, Ingestion Resolvers
**Avoids:** Pitfall 5 (review UI slower than manual entry), Pitfall 7 (no merge/split capability)

### Phase 5: Polish & Production Readiness
**Rationale:** User-facing quality-of-life improvements and operational requirements before launch.

**Delivers:**
- Processing progress indicator with staged updates
- Error recovery (retry per stage, partial success handling)
- Token/cost tracking and logging
- Parent-child relationship UI
- Image quality validation
- Workspace scoping verification
- Mobile camera capture testing (iOS/Android)

**Uses:** Existing infrastructure
**Addresses:** UX pitfalls, security, performance

### Phase Ordering Rationale

- **Storage first, pipeline second** — storage is useful independently and tested in isolation before LLM complexity
- **Upload before extraction** — validate file handling works before expensive LLM calls
- **LLM service before review UI** — review UI needs data to display; LLM must produce proposals
- **Review UI before polish** — core UX must work before adding progress indicators
- **Foundation phase critical** — entity resolution, two-pass prompts, staged state machine cannot be retrofitted easily

### Research Flags

**Phases needing deeper research during planning:**
- **Phase 3 (LLM Integration):** Prompt engineering iterative — will need testing with real workspace data to optimize context size, extraction quality, and cost. Plan for 2-3 iteration cycles.

**Phases with standard patterns (skip research-phase):**
- **Phase 1 (Foundation):** Image storage via filesystem/S3 is well-documented, established patterns
- **Phase 2 (Upload):** Multipart upload with Fastify is existing pattern in codebase (workspace-transfer)
- **Phase 4 (Review UI):** Standard React form/list patterns, already have component library (Radix UI)

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | **HIGH** | AI SDK, sharp, Fastify multipart all verified from docs/package registry. Gemini pricing LOW confidence (may have changed), but cost advantage vs. GPT-4o confirmed in principle. |
| Features | **HIGH** | Table stakes based on analysis of existing inventory/cataloging tools. Metadata field population as differentiator confirmed by research. |
| Architecture | **HIGH** | Patterns derived from actual codebase analysis. Workspace-transfer precedent provides concrete implementation reference. Pipeline architecture well-established in LLM space. |
| Pitfalls | **HIGH** | Well-trodden domain with extensive community learnings. Specific pitfalls verified against this project's architecture. Confidence scores per pitfall range MEDIUM-HIGH. |

**Overall confidence:** **HIGH**

### Gaps to Address

**LLM-native segmentation viability (MEDIUM confidence):**
The recommendation to use Gemini bounding boxes instead of SAM/YOLO is based on inference from vision model capabilities, not empirical testing. Bounding boxes should work well for clearly separated items but may struggle with overlapping/densely packed objects. **Mitigation:** Plan a spike/prototype early in Phase 3 to validate bounding box quality with real test photos before committing. Fallback is Replicate API for SAM 2 segmentation (sharp cropping code unchanged).

**Prompt optimization iteration count unknown:**
Two-pass prompt architecture is sound, but exact context size, category limit (10-15 suggested), and prompt wording will require iterative testing with workspace data. Initial prompts are educated guesses. **Mitigation:** Budget 2-3 iteration cycles in Phase 3 for prompt refinement based on extraction quality metrics.

**Mobile camera capture browser compatibility:**
`<input type="file" accept="image/*" capture="environment">` support varies by browser. iOS Safari and Android Chrome confirmed, but behavior differs (some open native camera, some open camera within browser). **Mitigation:** User testing on real devices required in Phase 5.

**Cost per extraction actual value:**
Gemini 2.5 Flash pricing ~$0.15/1M input tokens is LOW confidence (training data may be outdated). Cost advantage over GPT-4o (~$2.50/1M) is confirmed in principle. **Mitigation:** Log token usage from first integration. Calculate actual cost per extraction. Set budget alerts.

**Entity resolution fuzzy matching quality:**
Resolution layer design (ID-based matching + fuzzy name fallback) is architecturally sound, but fuzzy matching thresholds (how close is "Electronics" to "Electronic Devices"?) will need tuning. **Mitigation:** Start with strict ID-only matching. Add fuzzy matching as enhancement if LLM consistently returns names instead of IDs.

## Sources

### Primary (HIGH confidence)
- **Codebase analysis:** `itemize-graphql/src/` — all architecture patterns derived from actual code
- **Existing precedents:** `src/routes/workspace-transfer.ts`, `src/services/workspace-transfer/` — REST + multipart + service pattern confirmed
- **Package verification:** AI SDK npm registry, sharp documentation, Fastify multipart docs — version compatibility verified
- **Database schema:** `src/db/schema.ts` — confirmed asset/assetType fields are string-based (emoji/icons)
- **Nginx config:** `gateway/nginx.dev.conf` — confirmed `/api/*` routing and 100MB body limit

### Secondary (MEDIUM confidence)
- **LLM structured output patterns:** OpenAI/Anthropic/Google documentation — behaviors evolve with model updates but core patterns stable
- **Vision model capabilities:** Training data synthesis — bounding box support confirmed for Gemini, Claude lacks support
- **Pitfall patterns:** Extensive community learnings (OpenAI forums, HuggingFace discussions, production pipeline experience) — well-established but specific model behaviors may vary
- **Image-to-data pipeline patterns:** Receipt scanning, product cataloging, document extraction domains — mature patterns, high transferability

### Tertiary (LOW confidence)
- **Gemini 2.5 Flash pricing:** Training data, may have changed — verify current pricing during implementation
- **LLM segmentation quality:** Inference from capabilities, not empirical — spike/prototype required
- **EXIF handling specifics:** General iOS/Android behavior known, but edge cases exist

---
*Research completed: 2025-07-18*
*Ready for roadmap: yes*
