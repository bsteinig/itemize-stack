# Phase 3: LLM Extraction & Spatial Inference - Research

**Researched:** 2026-04-05
**Domain:** Vision LLM structured extraction, multi-pass pipeline, Vercel AI SDK + Gemini
**Confidence:** HIGH

## Summary

Phase 3 extends the existing ingest pipeline (validate -> store -> variants) with LLM-powered extraction stages. The POC at `scripts/image-poc/src/` has validated the core architecture: Gemini 2.5 Flash via Vercel AI SDK v6, two-pass extraction (identify -> metadata), array-based Zod schemas, and Sharp-based bounding box cropping. The production implementation adapts this proven pattern by replacing fixture data with real workspace queries and persisting results to a new `proposed_items` table.

The primary integration risk is **Zod version alignment** -- the POC uses Zod 3.25.76, but the backend uses Zod 4.1.12. Verified: AI SDK v6 (`ai@6.0.146`) supports both `zod@^3.25.76 || ^4.1.8`, and all POC schema patterns (`z.union()`, `z.array()`, `.describe()`, `.nullable()`, `.min()/.max()`) work identically in Zod 4. The second risk is an **API rename** -- the POC uses `result.experimental_output` which is deprecated in favor of `result.output`. The production code must use the non-deprecated API.

**Primary recommendation:** Adapt POC patterns directly with three changes: (1) use `output` instead of `experimental_output`, (2) use Zod 4 syntax, (3) replace fixture data with Drizzle queries for workspace categories/locations/metadata definitions. Add `proposed_items` table via Drizzle migration, extend pipeline stages, and add JSONB handling to the SQLite test adapter.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Dedicated `proposed_items` table -- each proposed item is a row with structured columns (name, description, category ref, location ref, parent ref, overall confidence, bounding_box JSONB, status, crop_image_key)
- **D-02:** Metadata stored as JSONB on the proposed_item row -- array of `{key, value, confidence}` objects matching the POC schema pattern
- **D-03:** Status lifecycle: pending -> accepted/rejected -- Phase 4 updates status in-place, then creates real items from accepted rows
- **D-04:** User edits stored on the proposed_item row -- changes persist across sessions so the user does not lose work; the row tracks both LLM original and user overrides
- **D-05:** Send all categories and all locations -- personal inventory workspaces have <50 categories typically, fits easily in LLM context window
- **D-06:** Pass 1 gets category names + IDs only -- keeps identification pass focused and token-efficient
- **D-07:** Pass 2 gets full metadata schemas for matched categories only -- same pattern validated in POC, avoids context explosion
- **D-08:** Locations (name + description) in both passes -- lightweight text, minimal token cost, helps both identification and spatial inference
- **D-09:** Skip non-visual metadata types -- do not send `date`, `json`, `user` fields to the LLM; only send `string`, `number`, `boolean`, `select`, `multi-select` (fields the LLM can actually extract from a photo)
- **D-10:** Crop immediately after Pass 1 -- bounding box crops generated before Pass 2 starts; crops can be stored in parallel with Pass 2 execution
- **D-11:** Crops stored under pipeline run path -- e.g., `{workspace}/ingest/{pipelineId}/crops/{itemIndex}.webp`, linked to proposed_items via `crop_image_key` column
- **D-12:** Two variants per crop -- thumbnail (200px) + display (800px), same as Phase 1 entity images
- **D-13:** Bounding box coordinates preserved on proposed_item alongside crop key -- enables Review UI overlay visualization (REVW-05)
- **D-14:** 10% padding on bounding boxes before cropping (validated in POC)
- **D-15:** `completed_empty` pipeline status for zero items found -- distinct from `completed` and `failed`
- **D-16:** One retry with simplified prompt on LLM API errors (timeout, rate limit, malformed response), then fail gracefully
- **D-17:** No confidence threshold -- include all items the LLM returns
- **D-18:** Token usage + cost + latency stored on pipeline_runs -- three new columns for debugging and future optimization

### Agent's Discretion
- Exact pipeline stage names for LLM extraction steps (extending Phase 2's validate -> store -> variants stages)
- Prompt template structure (building on POC patterns in `scripts/image-poc/src/llm.ts`)
- How workspace categories/locations are queried and formatted for LLM context
- `proposed_items` table column types, indexes, and migration strategy
- Error message copy for LLM-specific failures
- Whether to use a service class or functional module for the extraction service
- How to handle the "suggested new category" and "suggested new location" entity references in the proposed_items schema
- Retry prompt simplification strategy (what to remove from the prompt on retry)

### Deferred Ideas (OUT OF SCOPE)
- Multi-image batch extraction (BTCH-01, BTCH-02) -- v2 requirement
- GPT-4o fallback implementation -- provider-agnostic via Vercel AI SDK, but only Gemini for v1
- Duplicate detection against existing inventory (QUAL-01) -- v2 requirement
- Image quality pre-check before LLM call (QUAL-03) -- v2 requirement
- WebSocket/SSE for real-time extraction progress -- synchronous is fine for v1
- Extraction history/re-processing (WKFL-03) -- v2 requirement
- Confidence-based auto-accept (skip review for high-confidence items) -- future UX optimization
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| EXTR-01 | LLM identifies and extracts multiple items from a single group photo | Two-pass architecture from POC; Pass 1 with `pass1OutputSchema` returns array of identified items |
| EXTR-02 | LLM extracts item name for each identified item | Pass 1 schema includes `name: z.string()` per item |
| EXTR-03 | LLM suggests category for each item, matching existing workspace categories | `entityReferenceSchema` pattern (existingId or suggested); workspace categories queried via `findCategoriesByWorkspaceId()` |
| EXTR-04 | LLM generates description for each identified item | Pass 1 schema includes `description: z.string()` per item |
| EXTR-05 | LLM populates metadata fields based on matched category schema | Pass 2 receives full metadata definitions for matched categories; `metadataFieldSchema` array pattern |
| EXTR-06 | LLM provides confidence score per extracted field | `metadataFieldSchema` includes `confidence: z.number().min(0).max(1)` per field |
| EXTR-07 | LLM suggests new categories when items do not match existing ones | `entityReferenceSchema` union type: `{ existingId }` or `{ suggested }` |
| SPAT-01 | LLM infers item location from photo context, matching existing locations | Pass 2 includes location inference with `entityReferenceSchema`; locations queried via `findLocationsByWorkspaceId()` |
| SPAT-02 | LLM suggests new locations when photo context does not match existing ones | Same `entityReferenceSchema` pattern with suggested name |
| SPAT-03 | LLM infers one-level parent-child relationships | Pass 2 `parentItemName` field identifies container-contents relationships; `isContainer` flag from Pass 1 |
</phase_requirements>

## Standard Stack

### Core
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| ai | 6.0.146 | Vercel AI SDK -- `generateText` + `Output.object()` for structured LLM output | Provider-agnostic SDK validated in POC; handles structured output negotiation with Gemini |
| @ai-sdk/google | 3.0.58 | Gemini provider for Vercel AI SDK | Provides `createGoogleGenerativeAI()` factory; tested with `gemini-2.5-flash` in POC |
| zod | 4.1.12 | Schema definitions for LLM structured output | Already installed in backend; AI SDK 6 supports `^4.1.8`; all POC patterns verified compatible |
| sharp | 0.34.5 | Bounding box cropping + variant generation | Already installed; POC crop function directly reusable |
| drizzle-orm | 0.44.6 | ORM for proposed_items table + workspace data queries | Already installed; established pattern for all repo functions |

### Supporting
| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| drizzle-kit | 0.31.5 | Migration generation for new proposed_items table | Already installed; run `drizzle-kit generate` for new migration |
| uuid | 13.0.0 | Generate IDs for proposed_items | Already installed; same pattern as pipeline runs |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| Vercel AI SDK | Direct Gemini REST API | Lose provider abstraction, structured output negotiation, retry logic |
| Output.object() | generateObject() | generateObject is older API; Output.object() is current pattern, used in POC |

**Installation (new packages only):**
```bash
cd itemize-graphql && pnpm add ai @ai-sdk/google
```

**Version verification:** `ai@6.0.146` and `@ai-sdk/google@3.0.58` are current as of 2026-04-05 (verified via `npm view`). `zod@4.1.12`, `sharp@0.34.5`, `drizzle-orm@0.44.6` already installed.

## Architecture Patterns

### Recommended Project Structure
```
itemize-graphql/src/
  services/
    pipeline/
      ingest-pipeline.ts          # Extended: add LLM extraction stages after variants
      types.ts                    # Extended: add new stages + completed_empty status
    extraction/
      llm-service.ts              # Two-pass LLM extraction (adapted from POC llm.ts)
      schemas.ts                  # Zod schemas for LLM structured output (adapted from POC)
      context-builder.ts          # Build LLM context from workspace data
      crop-service.ts             # Bounding box cropping (adapted from POC crop.ts)
      types.ts                    # TypeScript types for extraction results
  repo/
    proposed-items.ts             # CRUD for proposed_items table
    pipeline-runs.ts              # Extended: support new columns
  db/
    schema.ts                     # Extended: proposed_items table definition
  env.ts                          # Extended: GOOGLE_API_KEY
drizzle/
  0004_*.sql                      # New migration for proposed_items + pipeline_runs columns
```

### Pattern 1: Two-Pass LLM Extraction
**What:** Split extraction into identification (Pass 1) and metadata enrichment (Pass 2) with cropping between passes.
**When to use:** Always -- this is the validated architecture from the POC.
**Flow:**
```
Pass 1 (identify)          Crop                   Pass 2 (metadata)        Persist
  image + categories  -->  bounding boxes   -->  cropped images +     -->  proposed_items
  + locations (names)      + 10% padding         full category schemas     rows in DB
                                                 + locations
```

**Example (production adaptation):**
```typescript
// Source: adapted from scripts/image-poc/src/llm.ts
import { generateText, Output } from 'ai';
import { createGoogleGenerativeAI } from '@ai-sdk/google';
import { z } from 'zod';
import { pass1OutputSchema } from './schemas.js';
import { env } from '../../env.js';

const google = createGoogleGenerativeAI({ apiKey: env.GOOGLE_API_KEY });
const model = google('gemini-2.5-flash');

export async function runPass1(
  imageBuffer: Buffer,
  mimeType: string,
  categoryContext: string,
  locationContext: string,
) {
  const start = Date.now();

  const result = await generateText({
    model,
    system: PASS1_SYSTEM_PROMPT,
    messages: [{
      role: 'user',
      content: [
        { type: 'image', image: imageBuffer, mimeType },
        { type: 'text', text: buildPass1UserPrompt(categoryContext, locationContext) },
      ],
    }],
    output: Output.object({ schema: pass1OutputSchema }),
  });

  // IMPORTANT: Use result.output, NOT result.experimental_output (deprecated)
  const output = result.output;
  if (!output) throw new Error('Pass 1 returned no structured output');

  return {
    items: output.items,
    usage: result.usage,  // LanguageModelUsage type
    durationMs: Date.now() - start,
  };
}
```

### Pattern 2: Workspace Context Building
**What:** Query real workspace data and format it for LLM prompts, replacing POC fixtures.
**When to use:** Before each LLM call.
**Example:**
```typescript
// Source: project conventions + POC patterns
import { findCategoriesByWorkspaceId } from '../../repo/categories.js';
import { findLocationsByWorkspaceId } from '../../repo/locations.js';
import { findMetadataDefinitionsByCategoryId } from '../../repo/metadata.js';
import { findSelectOptionsByDefinitionIds } from '../../repo/metadata.js';

// Visual metadata types that the LLM can extract from photos (D-09)
const VISUAL_TYPES = new Set(['string', 'number', 'boolean', 'select', 'multi-select']);

export async function buildCategoryContext(workspaceId: string): Promise<string> {
  const categories = await findCategoriesByWorkspaceId(workspaceId);
  // Pass 1: names + IDs only (D-06)
  return categories
    .map(c => `- ID: "${c.id}" | Name: "${c.name}" | Description: ${c.description || 'N/A'}`)
    .join('\n');
}

export async function buildMetadataContext(categoryId: string) {
  const definitions = await findMetadataDefinitionsByCategoryId(categoryId);
  const visualDefs = definitions.filter(d => VISUAL_TYPES.has(d.type));

  // Load select options for select/multi-select fields
  const selectDefs = visualDefs.filter(d => d.type === 'select' || d.type === 'multi-select');
  const selectOptions = await findSelectOptionsByDefinitionIds(selectDefs.map(d => d.id));
  const optionsByDef = new Map<number, string[]>();
  for (const opt of selectOptions) {
    const existing = optionsByDef.get(opt.definitionId) || [];
    existing.push(opt.label);
    optionsByDef.set(opt.definitionId, existing);
  }

  return visualDefs.map(d => {
    let desc = `- "${d.key}" (type=${d.type})`;
    const opts = optionsByDef.get(d.id);
    if (opts) desc += `, options=[${opts.join(', ')}]`;
    return desc;
  }).join('\n');
}
```

### Pattern 3: Pipeline Stage Extension
**What:** Extend the existing pipeline with new stages for LLM extraction.
**When to use:** Always -- the pipeline pattern is established.
**Example:**
```typescript
// Extended pipeline stages (types.ts)
export const PIPELINE_STAGES = [
  'validating',
  'storing_original',
  'generating_variants',
  'identifying_items',     // Pass 1: LLM identification
  'cropping_items',        // Bounding box crops
  'extracting_metadata',   // Pass 2: LLM metadata extraction
  'persisting_results',    // Save proposed_items
  'completed',
  'completed_empty',       // D-15: zero items found
  'failed',
] as const;

export type PipelineStage = typeof PIPELINE_STAGES[number];
export type PipelineStatus = 'processing' | 'completed' | 'completed_empty' | 'failed';
```

### Pattern 4: Entity Reference Storage for Suggested Categories/Locations
**What:** Store category/location references as nullable foreign keys for existing entities, with separate text columns for suggested new ones.
**When to use:** For proposed_items where the LLM may suggest a new category or location name.
**Example:**
```typescript
// proposed_items table design
export const proposedItems = pgTable('proposed_items', {
  id: text('id').primaryKey(),
  pipelineRunId: text('pipeline_run_id').notNull()
    .references(() => pipelineRuns.id, { onDelete: 'cascade' }),
  sortOrder: integer('sort_order').notNull(), // item index from LLM output
  name: text('name').notNull(),
  description: text('description'),

  // Category: either existing FK or suggested name (never both)
  categoryId: text('category_id').references(() => categories.id, { onDelete: 'set null' }),
  suggestedCategoryName: text('suggested_category_name'),

  // Location: either existing FK or suggested name (never both)
  locationId: text('location_id').references(() => locations.id, { onDelete: 'set null' }),
  suggestedLocationName: text('suggested_location_name'),

  // Parent-child: name reference to another proposed item in same run
  parentProposedItemId: text('parent_proposed_item_id'),

  // LLM extraction data
  confidence: text('confidence'),  // e.g., "0.85" -- overall item confidence as numeric
  isContainer: boolean('is_container').default(false),
  boundingBox: jsonb('bounding_box'),  // { x, y, width, height } normalized 0-1
  extractedMetadata: jsonb('extracted_metadata'), // [{key, value, confidence}]

  // Crop image
  cropImageKey: text('crop_image_key'),

  // Status lifecycle (D-03)
  status: text('status', { enum: ['pending', 'accepted', 'rejected'] })
    .notNull().default('pending'),

  // User edits (D-04) -- null until user modifies
  userEdits: jsonb('user_edits'),  // Phase 4 stores overrides here

  createdAt: timestamp('created_at', { mode: 'date', withTimezone: true })
    .notNull().default(sql`now()`),
});
```

### Anti-Patterns to Avoid
- **Using `z.record()` for metadata:** Gemini structured output does NOT support `z.record()` with complex value schemas. Always use `z.array()` of `{key, value, confidence}` objects. This was a hard lesson from the POC.
- **Using `result.experimental_output`:** Deprecated. Use `result.output` instead. The POC code must be updated during adaptation.
- **Sending all metadata schemas in Pass 1:** This causes context explosion and degrades identification quality. Pass 1 gets category names+IDs only (D-06). Pass 2 gets full schemas for matched categories (D-07).
- **Loading image from filesystem for LLM:** In production, the image is already in memory as a Buffer from the upload or from storage. Do NOT write to disk then read back. Pass the buffer directly.
- **Not filtering metadata types:** Must skip `date`, `json`, `user` types (D-09) -- the LLM cannot extract these from photos.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Structured output parsing | Custom JSON parsing + validation | `Output.object({ schema })` from Vercel AI SDK | Handles provider-specific structured output negotiation, retry on malformed JSON |
| LLM provider abstraction | Direct Gemini REST calls | `ai` + `@ai-sdk/google` | Provider-agnostic, handles auth, retries, token counting |
| Image cropping with padding | Manual pixel math | Adapt POC `cropBoundingBoxes()` from `scripts/image-poc/src/crop.ts` | Already handles EXIF rotation, bounds clamping, tiny crop detection, padding |
| Image variant generation | Custom resize logic | Existing `processImageVariants()` | Already generates thumbnail(200px) + display(800px) in WebP |
| Database migrations | Manual SQL | `drizzle-kit generate` | Consistent with existing migration pattern |
| Token usage tracking | Manual counting | `result.usage` from AI SDK (`LanguageModelUsage` type) | SDK tracks input/output tokens automatically |

**Key insight:** The POC has already solved the hard problems (prompt engineering, schema design, crop math). Production code adapts these solutions, it does not reinvent them.

## Common Pitfalls

### Pitfall 1: z.record() with Gemini Structured Output
**What goes wrong:** Gemini's structured output mode rejects `z.record()` schemas with complex value types. The LLM returns empty objects or errors.
**Why it happens:** Gemini's JSON schema implementation has limitations on `additionalProperties` patterns.
**How to avoid:** Always use `z.array(z.object({ key, value, confidence }))` for metadata. This is validated in the POC.
**Warning signs:** Empty metadata objects in LLM output, or `NoObjectGeneratedError` from the AI SDK.

### Pitfall 2: experimental_output Deprecation
**What goes wrong:** Using `result.experimental_output` works but triggers deprecation warnings and may break in future AI SDK versions.
**Why it happens:** The POC was written with an earlier API. AI SDK v6 promotes `output` parameter and `result.output` property.
**How to avoid:** Use `output: Output.object({ schema })` as the parameter name, and `result.output` to read the result.
**Warning signs:** TypeScript deprecation strikethrough on `experimental_output`.

### Pitfall 3: Token Usage Property Names
**What goes wrong:** POC uses `usage.promptTokens` / `usage.completionTokens` via manual extraction. The actual `LanguageModelUsage` type uses `inputTokens` / `outputTokens`.
**Why it happens:** POC did a manual cast `result.usage as unknown as Record<string, unknown>` to work around types.
**How to avoid:** Use the SDK's typed `result.usage` directly: `result.usage.inputTokens`, `result.usage.outputTokens`, `result.usage.totalTokens`.
**Warning signs:** Token counts showing as 0 or undefined.

### Pitfall 4: Furniture/Fixture Identification
**What goes wrong:** LLM identifies drawers, shelves, cabinets, tables as inventory items.
**Why it happens:** Without explicit exclusion instructions, the LLM treats everything visible as a potential item.
**How to avoid:** System prompt MUST include explicit exclusion: "DO NOT identify furniture, shelving, drawers, cabinets, walls, floors, or built-in fixtures". Validated in POC.
**Warning signs:** Proposed items list includes "Wooden Shelf", "Metal Drawer", etc.

### Pitfall 5: JSONB in SQLite Test Adapter
**What goes wrong:** Tests crash because the Drizzle migration generates `jsonb` columns, but the `pgToSqlite()` helper in `tests/helpers/database.ts` does not convert `jsonb` to a SQLite-compatible type.
**Why it happens:** No existing table uses `jsonb`, so the converter never needed to handle it. The `proposed_items` table introduces `jsonb` for `bounding_box`, `extracted_metadata`, and `user_edits`.
**How to avoid:** Add `jsonb` -> `text` conversion to the `pgToSqlite()` function in `tests/helpers/database.ts`. Also add `proposed_items` to the `clearTestDb()` delete order (before `pipelineRuns` due to FK).
**Warning signs:** "near jsonb: syntax error" in test output.

### Pitfall 6: Pass 2 Item Matching
**What goes wrong:** Pass 2 returns metadata for items that don't match Pass 1 names exactly, or returns fewer/more items than Pass 1 identified.
**Why it happens:** LLM may rephrase item names between passes.
**How to avoid:** Pass 2 prompt includes exact item names from Pass 1. Match by array index position, not by name string. The POC uses `itemName` matching but production should use index-based correlation.
**Warning signs:** Unmatched items after Pass 2, missing metadata for some proposed items.

### Pitfall 7: Missing GOOGLE_API_KEY Environment Variable
**What goes wrong:** Server crashes on startup or first LLM call because `GOOGLE_API_KEY` is not configured.
**Why it happens:** The env schema in `src/env.ts` does not include this variable yet.
**How to avoid:** Add `GOOGLE_API_KEY` to the env schema as optional (app should still start without it -- LLM calls will fail gracefully). Make it required only for LLM operations, not server startup.
**Warning signs:** Zod validation error on startup, or unclear error from @ai-sdk/google.

### Pitfall 8: Drizzle numeric Column for Confidence
**What goes wrong:** Using `integer` for confidence (0-1 float) truncates to 0 or 1.
**Why it happens:** Drizzle's `integer()` is PostgreSQL `integer`, not `numeric`/`real`.
**How to avoid:** Store confidence as `text` (string representation of float) or use `real()` / `doublePrecision()` from drizzle-orm/pg-core. Alternatively, store as integer 0-100 and divide by 100 on read. The JSONB approach for metadata fields already handles this (confidence is in the JSON).
**Warning signs:** All confidence values are 0 or 1 instead of 0.85, 0.72, etc.

## Code Examples

### LLM Schema Definitions (Zod 4 compatible)
```typescript
// Source: adapted from scripts/image-poc/src/schemas.ts for Zod 4
import { z } from 'zod';

export const entityReferenceSchema = z.union([
  z.object({ existingId: z.string().describe('ID of an existing entity') }),
  z.object({ suggested: z.string().describe('Suggested name for a new entity') }),
]);

export const boundingBoxSchema = z.object({
  x: z.number().min(0).max(1).describe('Top-left x coordinate, normalized 0-1'),
  y: z.number().min(0).max(1).describe('Top-left y coordinate, normalized 0-1'),
  width: z.number().min(0).max(1).describe('Width, normalized 0-1'),
  height: z.number().min(0).max(1).describe('Height, normalized 0-1'),
});

export const metadataFieldSchema = z.object({
  key: z.string().describe('The metadata field key'),
  value: z.union([z.string(), z.number(), z.boolean()])
    .nullable()
    .describe('Extracted value, or null if not visible'),
  confidence: z.number().min(0).max(1).describe('Confidence in this field extraction'),
});

// Pass 1: Item identification
export const pass1OutputSchema = z.object({
  items: z.array(z.object({
    name: z.string().describe('Concise item name'),
    description: z.string().describe('Brief description from the photo'),
    category: entityReferenceSchema,
    boundingBox: boundingBoxSchema,
    confidence: z.number().min(0).max(1),
    isContainer: z.boolean().describe('True if this is a portable container holding other items'),
  })),
});

// Pass 2: Metadata + spatial inference
export const pass2OutputSchema = z.object({
  items: z.array(z.object({
    itemName: z.string().describe('Name matching Pass 1 item'),
    metadata: z.array(metadataFieldSchema),
    location: entityReferenceSchema.nullable(),
    parentItemName: z.string().nullable().describe('Container item name, or null'),
  })),
});
```

### Pipeline Extension Pattern
```typescript
// Source: extending itemize-graphql/src/services/pipeline/ingest-pipeline.ts
// After the existing 'generating_variants' stage:

// Stage 4: LLM Pass 1 -- Identify items
await updatePipelineRun(pipelineId, { currentStage: 'identifying_items' });
logger.info({ pipelineId, stage: 'identifying_items' }, 'Pipeline: identifying items');

const categoryCtx = await buildCategoryContext(input.workspaceId);
const locationCtx = await buildLocationContext(input.workspaceId);
const pass1Result = await runPass1(input.buffer, input.mimeType, categoryCtx, locationCtx);

if (pass1Result.items.length === 0) {
  // D-15: completed_empty for zero items
  await updatePipelineRun(pipelineId, {
    status: 'completed_empty',
    currentStage: 'completed_empty',
    completedAt: new Date(),
    llmTokensUsed: pass1Result.usage.totalTokens ?? 0,
    llmLatencyMs: pass1Result.durationMs,
  });
  return { pipelineRunId: pipelineId, status: 'completed_empty', itemCount: 0 };
}

// Stage 5: Crop bounding boxes (D-10: crop before Pass 2)
await updatePipelineRun(pipelineId, { currentStage: 'cropping_items' });
const crops = await cropAndStoreItems(pass1Result.items, input.buffer, storageKey, storage);

// Stage 6: LLM Pass 2 -- Extract metadata
await updatePipelineRun(pipelineId, { currentStage: 'extracting_metadata' });
const pass2Result = await runPass2(input.buffer, input.mimeType, pass1Result.items, input.workspaceId);

// Stage 7: Persist proposed items
await updatePipelineRun(pipelineId, { currentStage: 'persisting_results' });
await persistProposedItems(pipelineId, pass1Result, pass2Result, crops);
```

### Token Usage Tracking
```typescript
// Source: Vercel AI SDK LanguageModelUsage type
// The result.usage gives typed access to token counts

const totalUsage = {
  inputTokens: (pass1Result.usage.inputTokens ?? 0) + (pass2Result.usage.inputTokens ?? 0),
  outputTokens: (pass1Result.usage.outputTokens ?? 0) + (pass2Result.usage.outputTokens ?? 0),
  totalTokens: (pass1Result.usage.totalTokens ?? 0) + (pass2Result.usage.totalTokens ?? 0),
};

// D-18: Store on pipeline_runs
await updatePipelineRun(pipelineId, {
  llmTokensUsed: totalUsage.totalTokens,
  llmCostEstimate: estimateCost(totalUsage), // ~$0.002/image based on POC
  llmLatencyMs: pass1Result.durationMs + pass2Result.durationMs,
});
```

### Retry with Simplified Prompt (D-16)
```typescript
// One retry with simplified prompt on LLM errors
async function runPass1WithRetry(
  imageBuffer: Buffer,
  mimeType: string,
  categoryContext: string,
  locationContext: string,
  logger: Logger,
): Promise<Pass1Result> {
  try {
    return await runPass1(imageBuffer, mimeType, categoryContext, locationContext);
  } catch (error) {
    logger.warn({ error }, 'Pass 1 failed, retrying with simplified prompt');
    // Simplification: remove category descriptions, keep only names + IDs
    const simplifiedCtx = simplifyContext(categoryContext);
    return await runPass1(imageBuffer, mimeType, simplifiedCtx, locationContext);
    // If this also fails, let the error propagate to pipeline error handler
  }
}
```

### Crop Adaptation from POC
```typescript
// Source: adapted from scripts/image-poc/src/crop.ts
// Key difference: accepts Buffer instead of file path, stores via StorageProvider

import sharp from 'sharp';
import type { StorageProvider } from '../image-storage/types.js';
import { processImageVariants } from '../image-processing.js';

export async function cropAndStoreItems(
  items: IdentifiedItem[],
  imageBuffer: Buffer,
  storageKeyPrefix: string,
  storage: StorageProvider,
): Promise<CropResult[]> {
  const image = sharp(imageBuffer).rotate();
  const metadata = await image.metadata();
  const imgWidth = metadata.width!;
  const imgHeight = metadata.height!;
  const results: CropResult[] = [];
  const PADDING = 0.10; // D-14

  for (let i = 0; i < items.length; i++) {
    const box = items[i].boundingBox;
    const padX = Math.round(box.width * imgWidth * PADDING);
    const padY = Math.round(box.height * imgHeight * PADDING);

    let left = Math.max(0, Math.round(box.x * imgWidth) - padX);
    let top = Math.max(0, Math.round(box.y * imgHeight) - padY);
    let width = Math.min(Math.round(box.width * imgWidth) + padX * 2, imgWidth - left);
    let height = Math.min(Math.round(box.height * imgHeight) + padY * 2, imgHeight - top);

    if (width < 10 || height < 10) continue; // skip tiny crops

    const cropBuffer = await sharp(imageBuffer)
      .rotate()
      .extract({ left, top, width, height })
      .webp({ quality: 85 })
      .toBuffer();

    // D-12: Two variants per crop (thumbnail 200px + display 800px)
    const variants = await processImageVariants(cropBuffer);

    // D-11: Store under pipeline run path
    const cropKey = `${storageKeyPrefix}/crops/${i}`;
    for (const variant of variants) {
      await storage.store(`${cropKey}/${variant.variant}.webp`, variant.buffer, 'image/webp');
    }

    results.push({ index: i, cropImageKey: cropKey, width, height });
  }

  return results;
}
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `experimental_output` param | `output` param on `generateText` | AI SDK v6 | POC code uses deprecated API; production must use `output` |
| `result.experimental_output` | `result.output` | AI SDK v6 | Same -- read structured output from `result.output` |
| `promptTokens`/`completionTokens` | `inputTokens`/`outputTokens` in `LanguageModelUsage` | AI SDK v6 | POC manually extracts wrong property names; use SDK types directly |
| Zod 3 | Zod 4 (`^4.1.8+`) | 2026 | Backend already on Zod 4.1.12; AI SDK supports both; all schema patterns compatible |
| `gemini-2.5-flash-preview-*` | `gemini-2.5-flash` | GA release | Preview model names deprecated; use `gemini-2.5-flash` (validated in POC) |

**Deprecated/outdated:**
- `experimental_output`: Use `output` parameter and `result.output` property instead
- `gemini-2.5-flash-preview-04-17` and similar preview models: Use `gemini-2.5-flash`
- `promptTokens`/`completionTokens` naming: Use `inputTokens`/`outputTokens` from `LanguageModelUsage`

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Vitest 3.2.4 |
| Config file | `itemize-graphql/vitest.config.ts` |
| Quick run command | `cd itemize-graphql && npx vitest run tests/unit/services/extraction.test.ts` |
| Full suite command | `cd itemize-graphql && npx vitest run` |

### Phase Requirements to Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| EXTR-01 | Multiple items extracted from group photo | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "identifies multiple items"` | No - Wave 0 |
| EXTR-02 | Item name extracted | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "extracts item names"` | No - Wave 0 |
| EXTR-03 | Category matching against workspace categories | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "matches existing categories"` | No - Wave 0 |
| EXTR-05 | Metadata fields populated from category schema | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "populates metadata"` | No - Wave 0 |
| EXTR-06 | Per-field confidence scores | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "confidence scores"` | No - Wave 0 |
| EXTR-07 | New category suggestion | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "suggests new categories"` | No - Wave 0 |
| SPAT-01 | Location inference | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "infers location"` | No - Wave 0 |
| SPAT-03 | Parent-child relationships | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "parent-child"` | No - Wave 0 |
| D-01 | proposed_items CRUD | unit (DB) | `npx vitest run tests/unit/repo/proposed-items.test.ts` | No - Wave 0 |
| D-10 | Crop after Pass 1 | unit | `npx vitest run tests/unit/services/crop-service.test.ts` | No - Wave 0 |
| D-15 | completed_empty status | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "completed_empty"` | No - Wave 0 |
| D-16 | Retry on LLM error | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "retry"` | No - Wave 0 |
| D-18 | Token tracking | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "token usage"` | No - Wave 0 |

### Testing Strategy Notes
- **LLM calls must be mocked** in unit tests. The `generateText` function should be mockable via dependency injection or vi.mock(). Tests validate schema parsing, context building, error handling, and result persistence -- NOT actual LLM quality.
- **Crop tests** can use Sharp to create synthetic test images (same pattern as `createTestJpeg()` in existing pipeline tests).
- **DB tests** use the existing SQLite test adapter with `useDatabaseTest()` hook.

### Sampling Rate
- **Per task commit:** `cd itemize-graphql && npx vitest run tests/unit/services/extraction.test.ts tests/unit/repo/proposed-items.test.ts`
- **Per wave merge:** `cd itemize-graphql && npx vitest run`
- **Phase gate:** Full suite green before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `tests/unit/services/extraction.test.ts` -- covers EXTR-01 through EXTR-07, SPAT-01 through SPAT-03, D-15, D-16, D-18
- [ ] `tests/unit/services/crop-service.test.ts` -- covers D-10, D-14 (cropping with padding)
- [ ] `tests/unit/repo/proposed-items.test.ts` -- covers D-01, D-02, D-03 (CRUD + status lifecycle)
- [ ] `tests/unit/services/context-builder.test.ts` -- covers D-05 through D-09 (workspace context formatting)
- [ ] Update `tests/helpers/database.ts` -- add `jsonb` -> `text` in `pgToSqlite()`, add `proposedItems` to `clearTestDb()`
- [ ] Framework install: `cd itemize-graphql && pnpm add ai @ai-sdk/google` -- new dependencies

## Open Questions

1. **Suggested entity reference storage pattern**
   - What we know: The POC uses `z.union([{ existingId }, { suggested }])` for both categories and locations. Proposed items need to store this discriminated union.
   - What is unclear: Whether to use two columns (e.g., `categoryId` + `suggestedCategoryName`) or a single JSONB column. Two columns enables FK constraints on existing IDs; JSONB is simpler but loses referential integrity.
   - Recommendation: Use two columns per entity reference (`categoryId` nullable FK + `suggestedCategoryName` nullable text). This provides FK integrity for existing matches and clear separation. A CHECK constraint can enforce that exactly one is non-null.

2. **Pass 2 item correlation strategy**
   - What we know: POC matches Pass 2 items to Pass 1 by `itemName` string. LLMs sometimes rephrase names between passes.
   - What is unclear: How reliable name-based matching will be with production data.
   - Recommendation: Use array index position as primary correlation (Pass 2 items must be in same order as Pass 1). Include item names in Pass 2 prompt as reinforcement, but do not rely on string matching.

3. **Overall confidence on proposed_item**
   - What we know: Pass 1 returns per-item confidence. Pass 2 returns per-field confidence in metadata.
   - What is unclear: Whether to store the Pass 1 confidence as-is, or compute a weighted average incorporating metadata confidences.
   - Recommendation: Store Pass 1 confidence as the item-level `confidence` field. Metadata field confidences are in the JSONB. Keep them separate -- the Review UI can display both.

## Sources

### Primary (HIGH confidence)
- POC source code: `scripts/image-poc/src/llm.ts`, `schemas.ts`, `crop.ts`, `types.ts` -- validated extraction patterns
- Backend source code: `itemize-graphql/src/services/pipeline/`, `src/db/schema.ts`, `src/repo/` -- existing infrastructure
- AI SDK type definitions: `node_modules/ai/dist/index.d.mts` -- verified `Output.object()`, `result.output`, `LanguageModelUsage` types
- Package manifests: `ai@6.0.146` peer dependency `zod: '^3.25.76 || ^4.1.8'` -- verified Zod 4 compatibility

### Secondary (MEDIUM confidence)
- npm registry: `npm view ai version` = 6.0.146, `npm view @ai-sdk/google version` = 3.0.58 -- current as of 2026-04-05
- POC test results documented in STATE.md: ~$0.002/image, 10-28s latency, 4K-7.6K tokens/image

### Tertiary (LOW confidence)
- None -- all findings verified against source code and type definitions

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH -- all packages verified via npm registry + POC validation + type inspection
- Architecture: HIGH -- directly adapting POC patterns that are proven; extending established pipeline
- Pitfalls: HIGH -- identified from POC learnings (z.record failure, furniture identification) and direct code inspection (JSONB in SQLite, API deprecation)
- Code examples: HIGH -- adapted from working POC code with verified API changes

**Research date:** 2026-04-05
**Valid until:** 2026-05-05 (stable -- AI SDK and Gemini model are GA, not rapidly changing)
