# Pitfalls Research

**Domain:** Image-to-structured-data LLM extraction pipeline for personal inventory
**Researched:** 2025-07-18
**Confidence:** HIGH (well-trodden domain with extensive community learnings; pitfalls verified against this project's specific architecture)

## Critical Pitfalls

### Pitfall 1: Over-Engineering Image Segmentation

**What goes wrong:**
Teams build an ML-based image segmentation pipeline (SAM, YOLO, etc.) to crop individual items before sending them to a vision LLM — adding massive complexity, a separate model dependency, and a fragile preprocessing step. The vision LLM (GPT-4o, Claude, Gemini) can already enumerate and describe multiple objects in a single image without pixel-level segmentation.

**Why it happens:**
"Image segmentation" sounds like a necessary first step in a multi-item pipeline. Traditional CV pipelines required it. But modern vision LLMs process the entire image holistically — they don't need cropped inputs to identify individual objects. The segmentation step becomes a costly middleman that introduces its own error modes (missed objects, wrong crop boundaries, over-segmentation of single items into parts).

**How to avoid:**
Start with a **single vision LLM call** that receives the full image and returns structured data for all identified items. The LLM acts as the "segmenter" conceptually — it identifies what's in the image and returns one JSON object per item. Only add actual image segmentation if the LLM consistently fails to distinguish items in dense/cluttered photos AND user testing confirms this is a real problem.

If cropped thumbnails per item are needed (for the review UI and to store with created items), use the LLM's bounding box output (ask it to return approximate regions) to crop *after* extraction, not before. Or generate thumbnails from the original image using LLM-described positions.

**Warning signs:**
- You're evaluating SAM/YOLO/Detectron2 before you've tested what the raw vision LLM can do with a full image
- Pipeline has a "segmentation service" as a separate component before any LLM call exists
- You're spending more time on segmentation accuracy than on extraction quality

**Phase to address:**
Phase 1 (Pipeline Foundation). Build LLM-only extraction first. Validate with real photos. Only add segmentation if LLM-only proves insufficient for multi-item photos — and even then, consider it a Phase 2+ enhancement.

---

### Pitfall 2: Prompt Context Explosion Degrading Output Quality

**What goes wrong:**
The prompt sends ALL categories (with all metadata definitions, all select options), ALL locations, and verbose instructions to the vision LLM. This burns tokens, increases cost, hits context limits, and — counterintuitively — *degrades* extraction quality. LLMs perform worse when overwhelmed with context; they start hallucinating matches to provided options instead of accurately describing what they see.

**Why it happens:**
The instinct is "give the LLM everything it needs to make perfect matches." Itemize has dynamic metadata schemas per category — a category "Electronics" might have fields `brand (string)`, `model (string)`, `warranty_expires (date)`, `condition (select: new/used/refurbished)`. Sending every category's full schema creates a massive prompt. With 20 categories averaging 5 metadata definitions each, you're adding thousands of tokens of schema context before the image is even processed.

**How to avoid:**
1. **Two-pass extraction:** First pass identifies items and suggests categories (lightweight prompt with just category names/descriptions). Second pass extracts metadata using only the matched category's schema.
2. **Summarize, don't dump:** Send category names and one-line descriptions, not full metadata schemas, in the initial pass. Only expand the relevant schema in the metadata extraction pass.
3. **Cap context:** Limit to the 10-15 most-used categories. If the LLM suggests "none of the above," let the user pick or create a category during review.
4. **Measure token usage:** Log prompt tokens vs. completion tokens per call. Set alerts if prompt tokens exceed a threshold (e.g., 2000 tokens of category context).

**Warning signs:**
- Prompt template is >3000 tokens before the image
- LLM responses start including categories that don't match what's visually in the image (it's pattern-matching to your context, not the photo)
- Extraction takes >15 seconds for a single image
- Cost per extraction exceeds $0.10

**Phase to address:**
Phase 1 (Pipeline Foundation). Design the prompt architecture with context budget in mind from day one. The two-pass approach should be the default architecture, not an optimization added later.

---

### Pitfall 3: LLM Output ↔ Domain Entity Resolution Gap

**What goes wrong:**
The LLM returns `{ "category": "Electronics" }` but the workspace has a category named "Electronic Devices." The LLM returns `{ "location": "Kitchen shelf" }` but the workspace has "Kitchen" and "Shelf - Kitchen." There's no resolution layer between free-text LLM output and the actual entities in the database, causing either hard failures (no match → null) or silent wrong matches.

**Why it happens:**
Structured output schemas define the *shape* of data, not the *valid values*. Even when you provide valid category/location names in the prompt, the LLM may rephrase, abbreviate, or slightly modify them. This is especially true for user-created entity names which may be idiosyncratic ("Ben's garage workbench" vs. what the LLM returns: "Garage Workbench").

**How to avoid:**
1. **Return IDs, not names:** In the prompt, provide entities as `{ id: "cat_123", name: "Electronics", description: "..." }` and instruct the LLM to return the `id`. LLMs are much better at copying an exact ID string than fuzzy-matching names.
2. **Fuzzy resolution layer:** Even with IDs, add a backend resolution step that handles: (a) LLM returned a valid ID → use it, (b) LLM returned a name instead of ID → fuzzy match against workspace entities, (c) LLM returned something unknown → flag as "new category/location suggestion" for user review.
3. **Allow "new" explicitly:** The schema should have an explicit `"category": { "existingId": "cat_123" } | { "suggested": "New Category Name" }` union type so the LLM can cleanly signal "this doesn't match anything you gave me."
4. **Validate in backend, not the LLM:** Never trust the LLM matched correctly. Always resolve entity references server-side before presenting to the user.

**Warning signs:**
- Proposed items show "Unknown category" frequently
- Users constantly change the LLM-suggested category during review
- Backend throws validation errors when trying to create items from LLM output
- Tests work with seed data but fail with real user-created categories

**Phase to address:**
Phase 1 (Pipeline Foundation). The entity resolution layer must be part of the initial pipeline design — it sits between LLM output parsing and review UI presentation.

---

### Pitfall 4: Single Atomic Pipeline Without Staged Failure Handling

**What goes wrong:**
The pipeline is implemented as one long async function: upload → validate → send to LLM → parse response → resolve entities → return results. Any failure at any step loses all progress. LLM API timeout after 20 seconds? Start over. JSON parse error on one item in a 5-item response? Lose all 5. Rate limit hit? User sees generic error.

**Why it happens:**
It's the natural way to write it — a sequential async pipeline. The failure modes of LLM APIs are different from traditional APIs though: they're slow (5-30s), expensive (can't cheaply retry), rate-limited, and their output is probabilistic (same input may produce different quality output on retry).

**How to avoid:**
1. **Pipeline state machine:** Model the pipeline as explicit stages with persisted state: `uploaded → processing → extracted → resolved → ready_for_review → accepted/rejected`. Store intermediate results at each stage.
2. **Partial success handling:** If the LLM returns 5 items but entity resolution fails for 1, present the 4 good ones and flag the 1 for manual completion. Don't fail the whole batch.
3. **Idempotent retry per stage:** If extraction fails, the user can retry just the LLM call without re-uploading. If resolution fails, retry resolution without re-calling the LLM.
4. **Timeout strategy:** Set aggressive timeouts on LLM calls (30s max). If the call times out, store the pipeline state and let the user retry or continue waiting via polling.

**Warning signs:**
- `try/catch` around the entire pipeline with a single error message
- No database record exists between "image uploaded" and "items ready for review"
- User has to re-upload the image after any failure
- No way to see "in progress" pipelines

**Phase to address:**
Phase 1 (Pipeline Foundation). The staged architecture must be the initial design. Retrofitting state management onto a monolithic pipeline is a rewrite.

---

### Pitfall 5: Review UI That's Slower Than Manual Entry

**What goes wrong:**
The review UI shows a list of proposed items with all fields. But editing a wrongly-categorized item requires: click edit → wait for category dropdown to load → scroll through categories → select → wait for metadata fields to refresh → fill in the new fields → save. This takes longer than just creating the item manually, making the entire ingestion pipeline net-negative for UX.

**Why it happens:**
The review UI is built as "the creation form, but pre-filled." But the interaction pattern is fundamentally different: users are *triaging* (accept/reject/quick-fix), not *authoring*. A creation form optimized for authoring is wrong for triage. The user needs to glance, confirm, and move on — not navigate a full form for each item.

**How to avoid:**
1. **Card-based triage, not form-based editing:** Show each proposed item as a compact card with the photo crop, name, category, and key metadata visible at a glance. Accept/reject are one-click actions on the card itself.
2. **Inline quick-edit:** Clicking a field on the card makes it editable in-place. No modal, no page navigation.
3. **Batch actions:** "Accept all," "Reject all," accept/reject by swiping or keyboard shortcuts.
4. **Confidence indicators:** Show which fields the LLM was confident about vs. uncertain. Let users focus their editing energy on low-confidence fields.
5. **Defer detail editing:** Accept the item with basic fields (name, category, location) and let users fill in metadata later through the normal item edit flow. Don't force complete metadata during review.

**Warning signs:**
- Review UI reuses the item creation form components unchanged
- Takes >5 seconds to review and accept a correctly-extracted item
- Users start skipping the pipeline and creating items manually
- More than 3 clicks to accept a single proposed item

**Phase to address:**
Phase 2 (Review UI). This is the make-or-break UX phase. The pipeline is worthless if the review step is painful. Design it as a purpose-built triage interface, not a repurposed CRUD form.

---

### Pitfall 6: Schema Hallucination From Overly Complex JSON Output

**What goes wrong:**
The LLM output schema asks for too many fields, including fields the LLM can't reliably infer from a photo (serial numbers, purchase dates, warranty info, weight, exact dimensions). The LLM fills these fields with plausible-sounding but fabricated values. A hammer gets `serial_number: "HM-2847"` — completely hallucinated. Users learn to distrust all extracted data, undermining the pipeline's value.

**Why it happens:**
The metadata schema from the categories is comprehensive — designed for manual entry where the user has the item in hand and can read labels. Feeding the entire schema to the LLM implies "fill all of these" even when the prompt says "only fill what you can see." LLMs are instruction-following machines that strongly prefer to produce output for every requested field.

**How to avoid:**
1. **Classify metadata fields by visual extractability:** Maintain a per-field-type heuristic: `brand` → often visible on products, `color` → highly visual, `serial_number` → sometimes visible but often wrong, `purchase_date` → never visually extractable, `weight` → never visual. Only include visually-extractable fields in the LLM prompt.
2. **Prefer omission over guessing:** Schema should use optional fields (`field?: string`) and the prompt should explicitly say "return null for any field you are not confident about from the image alone. Do NOT guess."
3. **Mark LLM-sourced values:** When presenting in the review UI, visually distinguish LLM-extracted values from empty fields. Don't present hallucinated values with the same confidence as genuine extractions.
4. **Post-extraction confidence filtering:** If the LLM provides confidence scores (request them in the schema), filter out low-confidence values before presenting to the user.

**Warning signs:**
- LLM response fills 100% of metadata fields (it should be ~30-50% for most photos)
- Values include specific numbers for things not visible in photos (serial numbers, model numbers from angle where label isn't visible)
- Users report "the AI made stuff up" during review

**Phase to address:**
Phase 1 (Pipeline Foundation) for schema design. Phase 2 (Review UI) for confidence indicators and "AI-suggested" visual treatment.

---

### Pitfall 7: Ambiguous Segmentation Granularity

**What goes wrong:**
User photographs a toolbox with tools inside. Is this 1 item (toolbox) or 1 parent + N children? A bookshelf with books — 1 item or 20? A bag of mixed screws — 1 item or separate items per screw type? The pipeline has no way to know what granularity the user wants, so it guesses wrong ~50% of the time.

**Why it happens:**
Item granularity is a *user intent* problem, not a *computer vision* problem. The same photo of a desk with a monitor, keyboard, and mouse could be: (a) 3 separate items, (b) 1 "desk setup" item, or (c) 1 parent "desk" with 3 children. There is no objectively correct answer — it depends on how the user wants to organize their inventory.

**How to avoid:**
1. **Default to moderate granularity with parent-child:** Identify distinct visible objects as separate items. If containment is obvious (items in a box, items on a shelf), create a one-level parent-child relationship. This is the PROJECT.md spec.
2. **Let the review UI handle merging/splitting:** The review UI should support: (a) merge two proposed items into one, (b) split one proposed item's description into separate items, (c) change parent-child relationships. This gives users control without requiring the LLM to read their mind.
3. **Prompt for intent (optional):** Before processing, optionally ask "What am I looking at?" with presets: "Individual items," "Items in a container," "A single item from multiple angles." This primes the LLM's extraction strategy.
4. **Don't over-segment:** Err on the side of fewer, higher-quality items. Users can always add more items manually; fixing 15 wrong items is worse than adding 3 missing ones.

**Warning signs:**
- Users frequently merge multiple proposed items during review
- Users frequently reject items that are "parts" of a single object (e.g., "Monitor stand" as a separate item from "Monitor")
- Parent-child relationships are assigned inconsistently

**Phase to address:**
Phase 1 (Prompt Design) for the default extraction strategy. Phase 2 (Review UI) for merge/split capabilities.

---

## Technical Debt Patterns

| Shortcut | Immediate Benefit | Long-term Cost | When Acceptable |
|----------|-------------------|----------------|-----------------|
| Hardcoded LLM provider (e.g., direct OpenAI SDK usage everywhere) | Faster initial development | Locked into one provider; can't switch when pricing changes or better models emerge; vision model quality varies significantly between providers | Never — wrap in a provider abstraction from day one (even a thin one) |
| Storing images as base64 in the database | No file storage infrastructure needed | Database bloat, slow queries, can't serve images via CDN, backups become huge | Never — use filesystem or S3-compatible storage |
| Inline prompt strings in pipeline code | Easy to see the full prompt | Impossible to A/B test prompts, no version history, prompt changes require code deploys | Only in initial prototype; extract to versioned prompt templates before production |
| Synchronous pipeline (request waits for LLM response) | Simple request/response flow | Blocks HTTP connection for 5-30s, nginx/Fastify timeouts, bad UX, can't retry individual stages | Acceptable for v1 if paired with appropriate timeout config; plan async from architecture |
| No token/cost tracking | Less infrastructure | Surprise API bills, can't optimize prompts by cost, no budget alerts | Never — log tokens per request from day one, even to just a log file |

## Integration Gotchas

| Integration | Common Mistake | Correct Approach |
|-------------|----------------|------------------|
| Vision LLM API (OpenAI/Anthropic/Google) | Sending full-resolution phone photos (3-12MB, 4000x3000px) as base64. Wastes tokens (vision models bill by image token count which scales with resolution), slows requests, may hit payload limits. | Resize images to 1024-2048px on the long edge before sending. Most vision models internally resize anyway; you're paying for tokens that get discarded. Keep original for storage, send downsized for extraction. |
| Vision LLM API | Assuming `response_format: { type: "json_schema" }` guarantees valid output. Structured output modes still occasionally produce malformed JSON, especially with complex nested schemas or when the model is uncertain. | Always validate with Zod on the backend. Have a fallback: if structured parsing fails, try to extract JSON from the raw text response (models sometimes wrap JSON in markdown code blocks even in JSON mode). |
| `@fastify/multipart` | Using default stream mode and trying to process the image while it's still uploading, leading to partial reads or race conditions with LLM calls. | Fully receive and save the file first (use `await file.toBuffer()` or save to disk), then process. Set `limits: { fileSize }` to reject oversized uploads early. |
| nginx gateway | Forgetting that `client_max_body_size 100M` is already set (it is in this project) but not considering `proxy_read_timeout` — default 60s may not be enough if the pipeline takes 20-30s and there's network overhead. | Set `proxy_read_timeout 120s` on the ingestion endpoint. Or better: make the pipeline async (POST returns a job ID, client polls for results). |
| Image EXIF data | Not handling EXIF orientation. Phone photos often have orientation stored in EXIF metadata, not in actual pixel rotation. The image displays correctly in a browser (which reads EXIF) but looks rotated when sent to the LLM via raw bytes/base64. | Use sharp or similar to auto-orient images based on EXIF before processing. `sharp(buffer).rotate()` (with no arguments) applies EXIF orientation. |
| LLM structured output | Defining schema with `enum` values for category names / location names. If the LLM can't match, it's forced to pick the closest enum value, silently misclassifying. | Use `string` type with a description listing valid options and a "none of the above" instruction. Or use the ID-based approach from Pitfall 3. |

## Performance Traps

| Trap | Symptoms | Prevention | When It Breaks |
|------|----------|------------|----------------|
| Processing full-resolution images through the entire pipeline | Each LLM call takes 10-20s instead of 3-8s; token costs 3-5x higher than necessary | Resize to 1024-2048px before LLM call; store original separately | Immediately — every request is slow from day one |
| Sequential LLM calls for multi-item extraction | Two-pass extraction (identify → extract metadata) runs serially: 5s + 5s per item × N items. A 5-item photo takes 55s. | After pass 1 (identify items), run pass 2 calls in parallel with `Promise.all()`. Each item's metadata extraction is independent. | At ≥3 items per photo |
| Loading all workspace categories + metadata + locations for every pipeline run | Database query fetches entire category tree with all metadata definitions and select options, even for extraction where most categories won't match | Cache workspace entity data with short TTL (categories/locations change infrequently). Fetch only names for pass 1; fetch full schema for matched categories only in pass 2. | At >50 categories or >20 locations per workspace |
| Storing image crops/thumbnails synchronously during pipeline processing | User waits for image cropping + storage in addition to LLM extraction | Generate crops asynchronously after user accepts items during review. Only show the original image (with highlight regions) during review. | Immediately — adds 1-3s per item to pipeline time |
| Not streaming LLM responses | User stares at a loading spinner for 10-30 seconds with no feedback | If using a two-pass architecture, stream partial results: show item names as pass 1 completes, then populate metadata fields as pass 2 completes for each item. Even without streaming, use SSE or polling to show incremental progress. | Immediately — perceived performance is as important as actual performance |

## Security Mistakes

| Mistake | Risk | Prevention |
|---------|------|------------|
| Not validating image content type server-side | Users (or attackers) upload non-image files (PDFs, executables, HTML with embedded scripts) that get stored and potentially served back. Path traversal via crafted filenames. | Validate MIME type via magic bytes (not just `Content-Type` header which is client-controlled). Use `file-type` npm package or `sharp` (which will throw on non-images). Sanitize filenames — generate UUIDs for stored files, never use original filenames in paths. |
| Sending user images to third-party LLM APIs without clear disclosure | Privacy violation. Users photographing personal possessions may not expect images to be sent to OpenAI/Anthropic/Google servers. Especially sensitive if photos contain personally identifying information (documents, labels with addresses). | Clearly disclose in the UI: "Your image will be processed by [Provider]'s AI service." Consider a first-time consent flow. Log which images were sent to which provider for compliance. Check provider data retention policies. |
| No workspace scoping on image access | Images from one workspace accessible if you know/guess the URL. The existing items table has workspace scoping but the image storage layer may not. | Serve images through an authenticated endpoint that checks workspace membership, not directly from a public static file path. Or use signed URLs with short expiry. |
| LLM prompt injection via image content | Adversarial images or images containing text that instructs the LLM to ignore its system prompt and return different data. Low risk for a personal inventory app but worth awareness. | Don't expose raw LLM output to other users. Validate LLM output against the expected schema strictly. The review-before-creation pattern already mitigates this — users see and approve everything. |

## UX Pitfalls

| Pitfall | User Impact | Better Approach |
|---------|-------------|-----------------|
| Loading spinner with no progress indication during 10-30s pipeline processing | Users think it's broken, refresh the page (losing the upload), or abandon the feature | Show staged progress: "Uploading image..." → "Analyzing photo..." → "Identifying items..." → "Extracting details..." Even if stages are approximate, perceived progress dramatically improves tolerance for wait times. |
| All-or-nothing acceptance (must review every item before any are created) | User identifies 5 items, 4 are perfect, 1 needs editing. Forced to deal with the problem item before getting the 4 good ones saved. | Allow per-item accept/reject. Accepted items can be created immediately. Remaining items stay in review. Let users "skip" items to come back to later. |
| No way to retry a single failed item | If extraction is clearly wrong for one item (e.g., LLM thought a plant was a lamp), user must reject it and manually create it. No option to say "try again for just this one." | Allow re-extraction for individual items, potentially with user-provided hints ("this is a succulent plant, not a lamp"). |
| Losing the review state on page navigation | User starts reviewing 5 items, navigates away to check something (e.g., what categories exist), comes back — review state is gone, pipeline must re-run. | Persist pipeline results to the database (see Pitfall 4 — pipeline state). Review state survives page refreshes and navigation. Show an indicator when pending reviews exist (badge on nav item). |
| Photo capture UX that's worse than the native camera app | Custom in-browser camera interface with poor focus, no flash control, delayed shutter. | Use `<input type="file" accept="image/*" capture="environment">` which opens the native camera app on mobile. Don't build a custom camera UI. For desktop, simple file picker is fine. |

## "Looks Done But Isn't" Checklist

- [ ] **Image pipeline:** Handles EXIF orientation — test with photos from iOS and Android (they encode orientation differently)
- [ ] **Structured output:** Handles LLM returning fewer items than actually in the photo — validate with cluttered/busy test photos, not just clean product shots
- [ ] **Structured output:** Handles LLM returning *more* items than the user intended (over-segmentation) — review UI supports easy rejection/merging
- [ ] **Category matching:** Works with user-created categories that have unusual names, not just seed data categories
- [ ] **Metadata extraction:** Gracefully handles categories with metadata types the LLM can't fill from photos (date, user, json) — these should be null/empty, not hallucinated
- [ ] **Entity resolution:** Works when the workspace has 0 categories and 0 locations (brand new workspace) — pipeline should still function, treating everything as "suggested new"
- [ ] **Error recovery:** User can recover from every failure mode without re-uploading the image
- [ ] **Workspace scoping:** Pipeline results are scoped to the correct workspace — test with a user who has multiple workspaces
- [ ] **Image storage:** Cleanup runs for images from rejected/abandoned pipeline runs — check after 1 week of usage that orphaned images aren't accumulating
- [ ] **Cost tracking:** Token usage and cost per pipeline run is logged — verify you know your per-extraction cost before going live
- [ ] **Mobile upload:** Works from mobile browsers with camera capture — test on actual iOS Safari and Android Chrome, not just desktop

## Recovery Strategies

| Pitfall | Recovery Cost | Recovery Steps |
|---------|---------------|----------------|
| Over-engineered segmentation (Pitfall 1) | MEDIUM | Remove segmentation service. Restructure pipeline to LLM-only. Segmentation-dependent code (crop coordinates, segment storage) needs rework. ~1-2 weeks. |
| Context explosion in prompts (Pitfall 2) | LOW | Restructure prompts to two-pass. Backend change only, no UI changes. ~2-3 days. |
| Missing entity resolution layer (Pitfall 3) | MEDIUM | Add fuzzy matching service + schema changes for "existing vs. suggested" in LLM output. Review UI needs update to show resolution results. ~1 week. |
| Monolithic pipeline without state (Pitfall 4) | HIGH | Requires new database table for pipeline state, splitting the pipeline function into stages, adding polling/SSE endpoint for status. Significant refactor. ~2 weeks. |
| Review UI is a repurposed CRUD form (Pitfall 5) | HIGH | Complete UI rewrite of the review experience. Cannot be incrementally improved if the foundation is wrong. ~1-2 weeks. |
| Schema hallucination (Pitfall 6) | LOW | Prompt engineering fix + add optional fields to schema. ~1-2 days of prompt iteration. |
| Ambiguous granularity (Pitfall 7) | LOW-MEDIUM | Add merge/split to review UI. Prompt adjustments. UI is ~3-5 days; prompt is ~1 day. |

## Pitfall-to-Phase Mapping

| Pitfall | Prevention Phase | Verification |
|---------|------------------|--------------|
| Over-engineered segmentation | Phase 1 — Pipeline Foundation | Verify: first working pipeline uses LLM-only, no separate segmentation model |
| Context explosion | Phase 1 — Prompt Design | Verify: prompt tokens logged per call; category context is summarized, not dumped |
| Entity resolution gap | Phase 1 — Pipeline Foundation | Verify: resolution layer exists between LLM output and review presentation; test with mismatched names |
| No staged failure handling | Phase 1 — Pipeline Architecture | Verify: pipeline state persisted to DB; can resume after failure at any stage |
| Review UI worse than manual | Phase 2 — Review UI | Verify: time-to-accept a correctly-extracted item is <3 seconds; user test with 5+ items |
| Schema hallucination | Phase 1 — Prompt Design | Verify: LLM returns null for non-visual fields; metadata fill rate is 30-60%, not 100% |
| Ambiguous granularity | Phase 1 — Prompt Design, Phase 2 — Review UI | Verify: prompt has clear granularity instruction; review UI supports reject/merge |
| Hardcoded LLM provider | Phase 1 — Pipeline Foundation | Verify: LLM calls go through an abstraction layer; switching provider requires changing one config, not pipeline code |
| Base64 DB storage | Phase 1 — Image Storage | Verify: images stored on filesystem/object storage; DB stores only path references |
| No cost tracking | Phase 1 — Pipeline Foundation | Verify: token usage logged for every LLM call; can query total cost per time period |
| EXIF orientation | Phase 1 — Image Processing | Verify: test photos from iOS and Android display correctly after processing |
| Image type validation | Phase 1 — Upload Endpoint | Verify: non-image files rejected with appropriate error; filenames sanitized |
| Privacy disclosure | Phase 2 — Review UI / Upload UI | Verify: user informed about third-party AI processing before first use |
| Review state persistence | Phase 1 — Pipeline State, Phase 2 — Review UI | Verify: page refresh during review does not lose proposed items |

## Sources

- Training data synthesis from extensive LLM pipeline engineering community (OpenAI forums, Anthropic docs, HuggingFace discussions) — MEDIUM confidence, patterns are well-established but specific version behaviors may vary
- Direct codebase analysis of Itemize's existing architecture (DB schema, nginx config, Fastify setup) — HIGH confidence
- Known behaviors of structured output modes across GPT-4o, Claude 3.5, Gemini 1.5 — MEDIUM confidence (model behavior evolves with updates)
- Common patterns from production image-to-data pipelines (receipt scanning, product cataloging, document extraction domains) — HIGH confidence, mature domain

---
*Pitfalls research for: Itemize image ingestion pipeline*
*Researched: 2025-07-18*
