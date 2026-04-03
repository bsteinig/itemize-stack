# Architecture Patterns: Image Ingestion Pipeline

**Domain:** Image-to-inventory pipeline integration with existing Fastify/GraphQL/PostgreSQL backend
**Researched:** 2025-07-14
**Confidence:** HIGH — based on concrete codebase analysis, existing patterns confirmed

## Recommended Architecture

The image ingestion pipeline integrates as a **new vertical slice** alongside existing CRUD operations. It introduces two new concerns — file I/O (image upload/storage) and external API calls (LLM) — that don't fit the existing GraphQL mutation pattern. The architecture adds a REST upload endpoint, a service-layer pipeline orchestrator, a file storage abstraction, and an LLM integration layer, while reusing the existing repo/schema/validation layers for entity creation.

### High-Level Flow

```
┌─────────────┐     POST /api/ingest      ┌──────────────────────┐
│  React UI   │ ──── (multipart file) ──→  │  Fastify REST Route  │
│  (capture/  │                            │  (ingest.ts)         │
│   upload)   │                            └──────────┬───────────┘
└──────┬──────┘                                       │
       │                                              │ authenticate, validate
       │                                              ▼
       │                                   ┌──────────────────────┐
       │                                   │  Ingestion Service   │
       │                                   │  (pipeline orches.)  │
       │                                   └──────────┬───────────┘
       │                                              │
       │                          ┌───────────────────┼──────────────────┐
       │                          ▼                   ▼                  ▼
       │                  ┌──────────────┐  ┌─────────────────┐  ┌────────────┐
       │                  │ File Storage  │  │ Segmentation    │  │  LLM       │
       │                  │ Service       │  │ Service         │  │  Service   │
       │                  │ (store orig,  │  │ (identify items │  │  (extract  │
       │                  │  crops)       │  │  in image)      │  │  data)     │
       │                  └──────────────┘  └─────────────────┘  └────────────┘
       │                                              │
       │                                              ▼
       │         GraphQL mutation             ┌──────────────────────┐
       │  ◄─── (createItemsFromIngestion) ── │  Ingestion Session   │
       │                                      │  (DB: pending items) │
       │         GET proposals                └──────────────────────┘
       │  ◄─── (query ingestionSession) ──────────────┘
       │
       ▼
┌─────────────┐     GraphQL mutations     ┌──────────────────────┐
│  Review UI  │ ──── (accept/edit/reject) │  Existing Repo Layer │
│  (confirm   │         per item          │  (items, categories, │
│   items)    │                           │   locations, etc.)   │
└─────────────┘                           └──────────────────────┘
```

### Component Boundaries

| Component | Responsibility | Location | Communicates With |
|-----------|---------------|----------|-------------------|
| **Upload Route** | REST endpoint: receive multipart image, authenticate, kick off pipeline | `src/routes/ingest.ts` | Auth layer, Ingestion Service |
| **Ingestion Service** | Orchestrate pipeline steps in order, manage ingestion session state | `src/services/ingestion/pipeline.ts` | File Storage, Segmentation, LLM, Ingestion Repo |
| **File Storage Service** | Store/retrieve images (original + crops), generate URLs | `src/services/storage/` | Filesystem or S3-compatible |
| **Segmentation Service** | Detect individual items in image, produce bounding boxes + crops | `src/services/ingestion/segmentation.ts` | File Storage (to read source, write crops) |
| **LLM Service** | Build prompt with image + context, call vision LLM, parse structured output | `src/services/ingestion/llm.ts` | External LLM API |
| **Ingestion Repo** | CRUD for ingestion sessions and proposed items | `src/repo/ingestion.ts` | Database (Drizzle) |
| **Ingestion Resolvers** | GraphQL queries/mutations for review UI | `src/graphql/` (added to existing) | Ingestion Repo, Existing Repos |
| **Review UI** | Display proposed items, allow edit/accept/reject | `itemize-web/src/components/ingestion/` | GraphQL API |
| **Entity Image Support** | New `images` table, association with items/categories/locations | `src/db/schema.ts` (extended) | Existing entity repos |

## Integration Points with Existing Architecture

### What Stays the Same

The pipeline's final output — creating items, categories, locations, and metadata — goes through the **existing repo functions**. The review UI calls existing `createItem`, `createCategory`, `createLocation` mutations (or new batch variants) with user-confirmed data. This means:

- Existing Zod validation applies to final item creation
- Existing DataLoaders work for querying created items
- Existing workspace scoping and auth patterns apply
- Existing soft-delete, history tracking, and audit trails apply

### What's New

1. **REST upload endpoint** — GraphQL doesn't handle multipart file uploads well. The existing codebase already has a REST precedent: `workspace-transfer.ts` uses `@fastify/multipart` for zip uploads. Follow the same pattern.

2. **Service layer** — The existing `services/workspace-transfer/` provides a pattern for complex multi-step operations. The ingestion pipeline is a similar bounded service with its own orchestration logic.

3. **Persistent session state** — New DB tables track the ingestion session (uploaded image, pipeline status, proposed items). This is new — the existing app is stateless request-response. But it's necessary because the pipeline is async-ish (upload → process → review → confirm).

4. **External API calls** — LLM integration is the first external API dependency beyond auth. Needs retry logic, timeout handling, and cost awareness.

5. **File storage** — First real file storage need. The existing `asset`/`assetType` fields on items/categories/locations are string URLs (emoji or icon references today). Real image storage needs a file storage layer.

### Pattern: REST for Upload, GraphQL for Everything Else

```
Upload flow:  POST /api/ingest/upload  →  REST (multipart)
              POST /api/ingest/:id/process  →  REST (triggers pipeline)

Review flow:  query ingestionSession(id)  →  GraphQL
              query proposedItems(sessionId)  →  GraphQL
              mutation acceptProposedItem(id, edits)  →  GraphQL
              mutation rejectProposedItem(id)  →  GraphQL
              mutation confirmIngestionSession(id)  →  GraphQL
```

This mirrors the existing split: REST for `workspace-transfer` (file-heavy), GraphQL for everything else.

## Data Flow

### Phase 1: Upload

```
1. User captures/selects image in React UI
2. Frontend POSTs multipart form to /api/ingest/upload
3. Route authenticates via Better Auth (same pattern as workspace-transfer)
4. Route validates workspace membership
5. File Storage Service saves original image to disk/S3
6. Ingestion Repo creates session record: { id, workspaceId, userId, status: 'uploaded', originalImagePath }
7. Route returns { sessionId, status: 'uploaded' }
```

### Phase 2: Process (Segment + Extract)

```
1. Frontend triggers processing: POST /api/ingest/:id/process (or automatic after upload)
2. Ingestion Service loads session from DB
3. Segmentation Service analyzes image:
   a. If single item → one segment (full image)
   b. If group → multiple segments with bounding boxes
   c. Crops saved to File Storage, paths recorded
4. For each segment:
   a. LLM Service builds prompt:
      - Segment image (base64 or URL)
      - Existing categories with metadata schemas (from categories + metadataDefinitions repos)
      - Existing locations (from locations repo)
      - Instructions for structured JSON output
   b. LLM returns structured data per segment:
      { name, description, categoryMatch: { existing: id } | { new: { name, description } },
        locationMatch: { existing: id } | { new: { name } },
        metadata: { [key]: value },
        parentRelationship: { isContainer: bool, containedSegmentIndices: [] } }
   c. Ingestion Service validates LLM output with Zod
5. Proposed items saved to DB via Ingestion Repo
6. Session status → 'ready_for_review'
7. Frontend polls or is notified → loads review UI
```

### Phase 3: Review + Create

```
1. Frontend queries ingestionSession(id) → gets proposed items
2. User reviews each proposed item:
   a. Edit name, description, category, location, metadata
   b. Accept or reject individual items
   c. Adjust parent-child relationships
3. User confirms session
4. For each accepted item:
   a. Create new categories/locations if proposed (via existing repos)
   b. Create item via existing createItem repo function
   c. Set metadata via existing metadata repo functions
   d. Associate stored image crop with created item
   e. Set parent-child relationships
5. Session status → 'completed'
6. Frontend navigates to created items
```

## New Database Tables

### Ingestion Sessions

```sql
ingestion_sessions (
  id              text PRIMARY KEY,
  workspace_id    text NOT NULL REFERENCES workspaces(id),
  user_id         text NOT NULL REFERENCES users(id),
  status          text NOT NULL,  -- 'uploaded' | 'processing' | 'segmenting' | 'extracting' | 'ready_for_review' | 'confirmed' | 'failed'
  original_image_path  text NOT NULL,
  error_message   text,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
)
```

### Proposed Items (Pipeline Output)

```sql
proposed_items (
  id              text PRIMARY KEY,
  session_id      text NOT NULL REFERENCES ingestion_sessions(id),
  segment_index   integer NOT NULL,
  crop_image_path text,
  status          text NOT NULL,  -- 'pending' | 'accepted' | 'rejected' | 'created'

  -- Extracted data (editable by user during review)
  name            text NOT NULL,
  description     text,
  quantity        integer DEFAULT 1,
  condition       text,

  -- Category resolution
  category_id     text REFERENCES categories(id),  -- matched existing
  new_category_name  text,                          -- suggested new
  new_category_description text,

  -- Location resolution
  location_id     text REFERENCES locations(id),    -- matched existing
  new_location_name  text,                          -- suggested new

  -- Parent-child
  proposed_parent_index  integer,  -- index of parent in same session

  -- Extracted metadata as JSON (validated on creation)
  extracted_metadata  text,  -- JSON: { definitionKey: value, ... }

  -- LLM confidence
  confidence      real,

  -- After creation
  created_item_id text REFERENCES items(id),

  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
)
```

### Entity Images (Foundational)

```sql
entity_images (
  id              text PRIMARY KEY,
  entity_type     text NOT NULL,  -- 'item' | 'category' | 'location'
  entity_id       text NOT NULL,
  image_path      text NOT NULL,
  thumbnail_path  text,
  mime_type       text NOT NULL,
  width           integer,
  height          integer,
  size_bytes      integer,
  source          text NOT NULL,  -- 'ingestion' | 'manual_upload'
  position        integer DEFAULT 0,
  created_at      timestamptz NOT NULL DEFAULT now()
)
```

This table decouples image storage from the existing `asset`/`assetType` fields (which are used for emoji/icon assets today). Entity images are a new, richer concept.

## Patterns to Follow

### Pattern 1: Service-Layer Pipeline (Follow workspace-transfer precedent)

**What:** Complex multi-step operations live in `src/services/`, not in resolvers or repos.
**Why:** The existing workspace-transfer feature already established this pattern. The ingestion pipeline is analogous — a multi-step process with its own validation, orchestration, and error handling.

**Structure:**
```
src/services/ingestion/
  pipeline.ts       — orchestrates upload → segment → extract → save
  segmentation.ts   — image analysis and cropping
  llm.ts            — prompt building, API call, response parsing
  prompt.ts         — prompt templates and context building
  types.ts          — shared types for pipeline
src/services/storage/
  index.ts          — storage interface
  local.ts          — local filesystem implementation
  s3.ts             — S3 implementation (later)
```

### Pattern 2: REST for File Operations, GraphQL for Data

**What:** Use REST routes for multipart uploads (like workspace-transfer does), expose review/CRUD via GraphQL.
**Why:** GraphQL multipart uploads are non-standard and complex. The codebase already uses this split pattern. `@fastify/multipart` is already installed.

**Example:**
```typescript
// src/routes/ingest.ts — follows workspace-transfer.ts pattern
export async function ingestionRoutes(fastify: FastifyInstance) {
  fastify.post('/api/ingest/upload', async (request, reply) => {
    const session = await auth.api.getSession({ headers: request.headers });
    if (!session?.user) {
      return reply.status(401).send({ error: 'Unauthorized' });
    }
    const data = await request.file();
    // ... validate, store, create session
  });
}
```

### Pattern 3: Zod Validation for LLM Output

**What:** Define a Zod schema for the expected LLM response and validate before storing.
**Why:** LLMs produce inconsistent output. Zod validation is already the standard in this codebase. Treating LLM output as untrusted external input (which it is) fits the existing pattern perfectly.

**Example:**
```typescript
// src/services/ingestion/types.ts
const llmExtractionSchema = z.object({
  items: z.array(z.object({
    name: z.string().min(1),
    description: z.string().optional(),
    category: z.union([
      z.object({ existingId: z.string() }),
      z.object({ suggestedName: z.string(), suggestedDescription: z.string().optional() }),
    ]),
    location: z.union([
      z.object({ existingId: z.string() }),
      z.object({ suggestedName: z.string() }),
    ]).optional(),
    metadata: z.record(z.unknown()).optional(),
    confidence: z.number().min(0).max(1),
  })),
  relationships: z.array(z.object({
    parentIndex: z.number(),
    childIndices: z.array(z.number()),
  })).optional(),
});
```

### Pattern 4: Context Injection for LLM Prompts

**What:** Load existing categories (with metadata schemas) and locations from the database to include in the LLM prompt, giving the model knowledge of the user's existing taxonomy.
**Why:** This is the key differentiator — the LLM maps items to the user's existing categories and populates the right metadata fields. Without context, it just guesses generic categories.

**Flow:**
```typescript
async function buildExtractionContext(workspaceId: string) {
  const categories = await findCategoriesByWorkspaceId(workspaceId);
  const locations = await findLocationsByWorkspaceId(workspaceId);

  // For each category, load its metadata schema
  const categorySchemas = await Promise.all(
    categories.map(async (cat) => ({
      id: cat.id,
      name: cat.name,
      description: cat.description,
      metadataFields: await findMetadataDefinitionsByCategoryId(cat.id),
    }))
  );

  return { categorySchemas, locations };
}
```

## Anti-Patterns to Avoid

### Anti-Pattern 1: GraphQL Mutations for File Upload

**What:** Using GraphQL mutations with base64-encoded images or custom multipart GraphQL.
**Why bad:** Bloats GraphQL schema, breaks standard tooling, adds encoding overhead. The codebase already solved this — workspace-transfer uses REST.
**Instead:** REST `POST /api/ingest/upload` with `@fastify/multipart`.

### Anti-Pattern 2: Synchronous Pipeline in Request Handler

**What:** Running the full segment → LLM → save pipeline inside the upload request handler.
**Why bad:** LLM calls take 5-30 seconds. Segmentation adds more. User gets a timeout or long spinner. Fastify's under-pressure plugin would reject requests under load.
**Instead:** Upload returns immediately with session ID. Processing runs in the background (or is triggered by a second request). Frontend polls for status.

### Anti-Pattern 3: Storing Images in PostgreSQL

**What:** Putting image binary data in blob columns.
**Why bad:** Bloats database, kills backup/restore performance, makes horizontal scaling harder.
**Instead:** Store images on filesystem (dev) or S3-compatible storage (prod). Database stores paths/URLs only.

### Anti-Pattern 4: Letting LLM Output Bypass Validation

**What:** Trusting LLM JSON output and inserting directly into the database.
**Why bad:** LLMs hallucinate field names, invent IDs that don't exist, produce malformed JSON. Existing repo functions have their own validation — but the LLM output must be validated *before* it reaches the review UI too.
**Instead:** Zod-validate LLM output immediately. Fall back to partial results on validation failure. Show confidence scores in review UI.

### Anti-Pattern 5: One Giant Service File

**What:** Putting segmentation, LLM calls, file storage, and pipeline orchestration in a single file.
**Why bad:** Untestable, hard to swap implementations, hard to understand.
**Instead:** Separate concerns: `pipeline.ts` orchestrates, `segmentation.ts` handles image analysis, `llm.ts` handles API calls, `storage/` handles file I/O. Each is independently testable.

## Suggested Build Order (Dependencies)

The pipeline has strict dependencies that dictate implementation order:

```
Phase 1: Foundation (no pipeline dependency)
├── Entity images table + storage service
├── File upload REST endpoint pattern
└── Ingestion session DB tables

Phase 2: Pipeline Core (depends on Phase 1)
├── Segmentation service (depends on storage)
├── LLM service (independent, but needs prompt context)
├── Pipeline orchestrator (depends on segmentation + LLM)
└── Ingestion repo (CRUD for sessions + proposed items)

Phase 3: GraphQL + Review (depends on Phase 2)
├── GraphQL types/resolvers for ingestion sessions
├── Review UI components
└── Accept/reject/edit flow → existing creation repos

Phase 4: Polish (depends on Phase 3)
├── Image display on existing entities
├── Error recovery / retry
└── Cost tracking / metrics
```

### Build Order Rationale

1. **Entity images + storage first** — This is a foundational data model change needed by the pipeline AND useful independently. Items/categories/locations gain image capability regardless of ingestion.

2. **File upload endpoint before pipeline** — Validate the upload → store → retrieve cycle before adding LLM complexity. This can be tested in isolation.

3. **LLM service can develop in parallel with segmentation** — They're independent until the orchestrator ties them together. LLM service only needs a test image and category context to develop.

4. **Review UI last** — It depends on the pipeline producing proposed items. Can't build the review UI without data to review.

## Scalability Considerations

| Concern | V1 (single user) | Future (multi-user) |
|---------|-------------------|---------------------|
| **Image storage** | Local filesystem (`data/images/`) | S3-compatible (MinIO or cloud) |
| **Pipeline execution** | In-process, sequential | Job queue (BullMQ/pg-boss) |
| **LLM calls** | Direct API call, await response | Queue with rate limiting |
| **Segmentation** | In-process sharp/canvas | Could offload to worker |
| **Concurrency** | One pipeline at a time per user | Multiple via job queue |

For V1, in-process execution is fine. The pipeline is user-initiated, single-image, and the user waits for results. A job queue adds complexity without benefit at this scale. But the service abstraction means swapping to a queue later is straightforward.

## File Storage Architecture

```
data/
  images/
    {workspaceId}/
      originals/
        {sessionId}.{ext}          — uploaded original
      segments/
        {sessionId}/
          segment-{index}.{ext}    — cropped segments
      entities/
        {entityType}/
          {entityId}/
            {imageId}.{ext}        — associated entity image
            {imageId}-thumb.{ext}  — thumbnail
```

**Storage interface** (allows local → S3 swap):
```typescript
interface StorageService {
  store(key: string, buffer: Buffer, mimeType: string): Promise<string>;  // returns path/URL
  retrieve(key: string): Promise<Buffer>;
  delete(key: string): Promise<void>;
  getUrl(key: string): string;
}
```

**Serving images:** Add a new nginx location block for `/images/` that serves from the storage directory (dev), or proxy to S3 (prod). This avoids routing image serving through Node.js.

## LLM Integration Architecture

```typescript
interface LLMService {
  extractItems(params: {
    image: Buffer;
    mimeType: string;
    context: ExtractionContext;
  }): Promise<ExtractionResult>;
}

interface ExtractionContext {
  categories: Array<{
    id: string;
    name: string;
    description: string | null;
    metadataFields: Array<{
      key: string;
      type: string;
      options?: string[];  // for select fields
    }>;
  }>;
  locations: Array<{
    id: string;
    name: string;
    description: string | null;
  }>;
}
```

The LLM service is a **stateless function**: image + context in, structured JSON out. No conversation state, no tool calling, no multi-turn. This simplifies everything:
- Easy to test with fixtures
- Easy to swap providers
- Easy to retry on failure
- Cost is predictable (one call per segment)

## Integration with Existing Nginx Gateway

The nginx config already routes `/api/*` to the backend. The new upload endpoint at `/api/ingest/upload` automatically gets routed correctly. The existing `client_max_body_size 100M` supports image uploads.

For image serving, add:
```nginx
location /images/ {
    alias /path/to/data/images/;
    expires 30d;
    add_header Cache-Control "public, immutable";
}
```

## Sources

- **Codebase analysis:** `itemize-graphql/src/` — all patterns derived from actual code (HIGH confidence)
- **Workspace transfer precedent:** `src/routes/workspace-transfer.ts` and `src/services/workspace-transfer/` — confirmed REST + multipart + service pattern (HIGH confidence)
- **Existing schema:** `src/db/schema.ts` — confirmed `asset`/`assetType` fields exist but are string-based (emoji/icons), not file storage (HIGH confidence)
- **Existing packages:** `@fastify/multipart` already installed, `zod` v4 for validation (HIGH confidence)
- **Nginx config:** `gateway/nginx.dev.conf` — confirmed `/api/*` routing and 100MB body limit (HIGH confidence)
