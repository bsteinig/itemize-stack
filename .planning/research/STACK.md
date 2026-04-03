# Technology Stack — Image Ingestion Pipeline

**Project:** Itemize — Image Ingestion Milestone
**Researched:** 2025-07-15 (revised 2025-07-13)
**Scope:** NEW dependencies only. Existing stack (Fastify, Mercurius, Drizzle, React, TanStack, etc.) is not re-evaluated.

---

## Recommended Stack

### LLM Integration — Vercel AI SDK

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| `ai` | ^6.0.145 | Core SDK — `generateText` + `Output.object()` for structured vision extraction | Provider-agnostic, native Zod schema → JSON structured output, image input via `ImagePart`. Zod 4 compatible (`^4.1.8` peer dep matches project's `^4.1.12`). **IMPORTANT:** `generateObject` is deprecated in v6 — use `generateText` with `Output.object({ schema })` instead (verified from source). | HIGH |
| `@ai-sdk/google` | ^3.0.57 | Primary LLM provider — Gemini models | Gemini 2.5 Flash is the recommended primary model (see Model Selection below). Google provider has first-class bounding box support for object detection in images. | HIGH |
| `@ai-sdk/openai` | ^3.0.50 | Fallback LLM provider — GPT-4o models | Provider-agnostic design means zero-cost fallback. If Gemini is down or underperforms on certain image types, swap with one line. Worth installing upfront. | MEDIUM |

**⚠️ Critical API change in AI SDK v6 — `generateObject` is deprecated:**
```typescript
// ❌ OLD (deprecated in v6 — still works but will be removed):
import { generateObject } from 'ai';
const { object } = await generateObject({
  model: google('gemini-2.5-flash'),
  schema: z.object({ ... }),
  messages: [...]
});

// ✅ NEW (v6 pattern — use this):
import { generateText, Output } from 'ai';
const { output } = await generateText({
  model: google('gemini-2.5-flash'),
  output: Output.object({
    schema: z.object({
      items: z.array(z.object({
        name: z.string(),
        category: z.string(),
        boundingBox: z.object({
          yMin: z.number(), xMin: z.number(),
          yMax: z.number(), xMax: z.number(),
        }),
        description: z.string(),
        metadata: z.record(z.string()),
      })),
    }),
  }),
  messages: [{
    role: 'user',
    content: [
      { type: 'image', image: imageBuffer },  // Buffer or base64
      { type: 'text', text: promptWithCategorySchemas },
    ],
  }],
});
```
Source: Verified from `generate-object.ts` in AI SDK v6 source — JSDoc annotation reads `@deprecated Use generateText with an output setting instead.`

**Why AI SDK over raw OpenAI/Google SDKs:**
- `generateText` + `Output.object({ schema: z.object({...}) })` returns typed, validated data — no manual JSON parsing, no schema enforcement gymnastics
- Automatic retries with schema validation failures
- Provider swap is a single line change (`google('gemini-2.5-flash')` → `openai('gpt-4o')`)
- Zod 4 compatible — reuse existing validation schemas from the app
- The project already uses Zod 4 pervasively; AI SDK's structured output leverages the same schemas

**Why NOT raw `openai` or `@google/generative-ai` SDKs:**
- Locks you into one provider. Vision model quality varies by image type — flexibility matters.
- Manual JSON schema construction instead of Zod → duplicated type definitions
- No automatic validation/retry on malformed output

### Vision Model Selection

| Model | Role | Why | Cost (per 1M input tokens) | Confidence |
|-------|------|-----|---------------------------|------------|
| **Gemini 2.5 Flash** | Primary — extraction + bounding boxes | Best cost/quality ratio for vision tasks. Native bounding box output (returns normalized coordinates). Structured output mode. Large context window handles high-res images + schema context easily. ~$0.15/1M input tokens makes it viable for a personal app. | ~$0.15 | HIGH |
| **GPT-4o** | Fallback — extraction only | Excellent vision understanding. Strong structured output. More expensive (~$2.50/1M). Use when Gemini quality is insufficient for specific image types. | ~$2.50 | HIGH |

**Why Gemini 2.5 Flash as primary over GPT-4o:**
- **10-15x cheaper** per request — critical for a personal app where users may photograph dozens of items
- **Native bounding box detection** — Gemini can return `[y_min, x_min, y_max, x_max]` normalized coordinates for objects in an image without separate prompting tricks. This is how we extract crop regions for individual items.
- **Structured output quality** — comparable to GPT-4o for this use case (extracting names, categories, descriptions from photos of physical objects)

**Why NOT Claude for this pipeline:**
- Claude (Sonnet 4/Opus 4) has excellent vision but **no native bounding box output** — it cannot reliably return spatial coordinates for objects. This is a hard blocker for the "segment items from a group photo" requirement.
- If bounding boxes weren't needed (single-item photos only), Claude would be a strong contender.

**Why NOT a dedicated segmentation model (SAM, YOLO):**
- Running SAM 2 or YOLO requires either a Python sidecar, ONNX runtime, or a third-party API (Replicate, Roboflow)
- Adds significant infrastructure complexity (GPU requirements, model serving, a second service)
- Modern vision LLMs with bounding box support achieve "good enough" object detection for photographed household items
- A two-step approach (YOLO detect → LLM extract per crop) is 2x the API calls and 2x the latency
- **One LLM call does both:** identify items with bounding boxes AND extract structured data per item

**Segmentation strategy (LLM-native):**
1. Send full image to Gemini 2.5 Flash
2. Prompt requests: identify all distinct items, return bounding boxes + structured data per item
3. Backend uses sharp to crop the original image at returned coordinates
4. Cropped images stored as item thumbnails

This is simpler, cheaper, and has fewer failure modes than a dedicated segmentation model.

### Image Processing

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| `sharp` | 0.34.5 | Resize, crop, format conversion, thumbnail generation | Undisputed standard for Node.js image processing. Uses libvips (C library) — 4-5x faster than ImageMagick. Supports JPEG/PNG/WebP/AVIF. Handles EXIF rotation automatically. Streaming-capable for large images. | HIGH |

**What sharp handles in this pipeline:**
- **Pre-LLM:** Resize oversized uploads to reasonable dimensions (e.g., 2048px max) before sending to LLM (saves API cost and latency)
- **Post-LLM:** Crop original image at bounding box coordinates to extract individual item images
- **Storage prep:** Generate WebP thumbnails at multiple sizes (e.g., 200px, 600px) from crops
- **Metadata:** Extract EXIF data (orientation, camera info) — sharp handles EXIF rotation during processing

**Why NOT other image libraries:**
- `jimp`: Pure JS, 5-10x slower than sharp, no AVIF/WebP encoding
- `gm`/`imagemagick`: Requires system-level ImageMagick install, slower, more memory-hungry
- `canvas` (`@napi-rs/canvas`): For drawing/compositing, not optimized for format conversion and resizing
- `Pillow`/Python: Would require a Python sidecar — unnecessary complexity

### Image Storage

**Recommendation: Local filesystem for v1 with a storage abstraction layer.**

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| Local filesystem | N/A (Node.js built-in `fs/promises`) | Primary image persistence for v1 | Simplest solution for a personal/single-server app. Docker volume mount ensures persistence. Served through existing nginx gateway with caching headers. Zero additional infrastructure. | HIGH |
| Storage abstraction interface | N/A (build it) | Future-proof for S3 migration | Clean `store(key, buffer)` / `getUrl(key)` / `delete(key)` interface. V1: filesystem implementation. Future: swap to `@aws-sdk/client-s3` + MinIO/R2 with zero pipeline code changes. | HIGH |

**V1 storage layout (filesystem):**
```
data/images/
  {workspaceId}/
    originals/
      {imageId}.webp          ← Original upload (preserved)
    crops/
      {imageId}/{itemIndex}.webp  ← Per-item crops from segmentation
    thumbnails/
      {imageId}/{itemIndex}_200.webp  ← Small thumbnails
      {imageId}/{itemIndex}_600.webp  ← Medium thumbnails
```

**V1 serving through nginx (already in stack as gateway):**
```nginx
location /images/ {
    alias /app/data/images/;
    expires 1y;
    add_header Cache-Control "public, immutable";
    add_header X-Content-Type-Options "nosniff";
}
```

**Docker volume (add to docker-compose):**
```yaml
services:
  graphql:
    volumes:
      - image-data:/app/data/images
  gateway:
    volumes:
      - image-data:/app/data/images:ro  # nginx serves images read-only

volumes:
  image-data:
```

**Why filesystem over S3/MinIO for v1:**
- Personal app on a single Docker Compose server — S3 adds an entire service container (MinIO), S3 client dependencies (~1.5MB), presigned URL logic, and bucket lifecycle management for zero practical benefit.
- Docker volumes are persistent and backed up the same way as the postgres data volume.
- nginx (already the gateway) serves static files with proper caching — no need for presigned URLs.
- The storage abstraction layer means migrating to S3 is a ONE FILE change when/if needed.

**When to upgrade to S3-compatible storage (future milestone):**
- Multi-server deployment (images must be shared across nodes)
- CDN integration needed (R2/S3 + CloudFront/Cloudflare)
- Storage exceeds local disk capacity
- Presigned uploads directly from browser to storage

**S3 upgrade path (documented for future):**
```bash
pnpm add @aws-sdk/client-s3@^3.1023.0 @aws-sdk/s3-request-presigner@^3.1023.0
# Add MinIO container to docker-compose for dev
# Implement S3ImageStorage class conforming to the storage interface
# Swap implementation in DI container — zero changes to pipeline code
```

### File Upload (already partially in stack)

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| `@fastify/multipart` | 9.4.0 (update from 9.3.0) | Multipart form upload handling | **Already installed** (`^9.3.0`). Handles file uploads with streaming support. Used today for workspace import/export. No new dependency needed — just new route handlers. | HIGH |

**Frontend upload:** No additional library needed. The browser `fetch` API with `FormData` plus a `<input type="file" accept="image/*" capture="environment">` handles camera capture and file selection. React-dropzone (15.0.0) is optional for drag-and-drop UX polish but not required for v1.

### Supporting Libraries

| Library | Version | Purpose | When to Use | Confidence |
|---------|---------|---------|-------------|------------|
| `node:crypto` | Built-in | Content-addressable filenames for stored images | `createHash('sha256')` on image buffer for deduplication-safe filenames. Prevents overwrite conflicts. No new dependency. | HIGH |
| `exifr` | 7.1.3 | EXIF metadata extraction (optional) | Only if EXIF data (GPS location, camera model) is needed for extraction context. Sharp handles EXIF rotation internally. Skip for v1 unless location inference from EXIF GPS is desired. | LOW |

**Why NOT nanoid for storage keys:**
The project uses `uuid` throughout (v13.0.0 already installed). Introducing a second ID scheme for image storage keys creates inconsistency. Use UUIDs or content-based hashes (`node:crypto`) instead.

---

## Alternatives Considered

| Category | Recommended | Alternative | Why Not |
|----------|-------------|-------------|---------|
| LLM SDK | AI SDK (`ai`) | Raw `openai` / `@google/generative-ai` | Provider lock-in, manual schema enforcement, no auto-retry on validation failure |
| LLM SDK | AI SDK (`ai`) | LangChain.js | Massive dependency tree, over-abstracted for this use case (single structured extraction call), LangChain's JS ecosystem lags its Python one |
| Primary model | Gemini 2.5 Flash | GPT-4o | 10-15x more expensive per call, no native bounding box support |
| Primary model | Gemini 2.5 Flash | Claude Sonnet 4 | No bounding box output capability — cannot extract crop regions |
| Segmentation | LLM bounding boxes | SAM 2 (Segment Anything) | Requires Python sidecar or ONNX runtime, GPU for reasonable speed, massive model files (~2.5GB), overkill for household item detection |
| Segmentation | LLM bounding boxes | YOLO v8/v11 | Same infrastructure burden as SAM. Better for real-time detection but still needs a separate service. The LLM already "sees" the image. |
| Segmentation | LLM bounding boxes | Replicate API (hosted SAM) | Adds third-party dependency, per-call costs on top of LLM costs, another failure point, latency from cold starts |
| Segmentation | LLM bounding boxes | `@huggingface/transformers` (local ONNX) | Promising (v4.0.1 supports Node.js), but SAM/YOLO models via ONNX on CPU are slow (5-15s). Not worth the complexity when the LLM call handles it. |
| Image processing | `sharp` | `jimp` | Pure JS, 5-10x slower, no WebP/AVIF encoding |
| Image processing | `sharp` | `@napi-rs/image` | Newer, smaller community, less battle-tested than sharp |
| Storage (v1) | Local filesystem + nginx | S3/MinIO | Over-engineered for personal app. Extra container, ~1.5MB of AWS SDK deps, presigned URL complexity. Filesystem + Docker volume + nginx is simpler and works identically. |
| Storage (v1) | Local filesystem + nginx | PostgreSQL BYTEA / large objects | Bad for images >100KB, bloats DB, complicates backup/restore, can't serve directly |
| Storage client | Defer to future | `@aws-sdk/client-s3` (3.1023.0) | Not needed for v1 filesystem approach. Install when S3 migration is justified. |
| Job queue | Synchronous pipeline | BullMQ + Redis | Single-image pipeline completes in 5-15s (LLM call dominates). Adding Redis + queue infrastructure is unjustified for v1. Revisit for batch ingestion. |
| Frontend upload | Native `<input>` + `fetch` | `react-dropzone` | Nice-to-have for drag-drop UX, but not needed for camera capture flow. Can add later. |

---

## Environment Variables (New)

```bash
# LLM Provider (add to env.ts Zod schema)
GOOGLE_GENERATIVE_AI_API_KEY=       # Gemini API key (required for primary)
OPENAI_API_KEY=                      # GPT-4o fallback (optional)

# Image Pipeline
IMAGE_STORAGE_PATH=./data/images     # Base path for image storage (Docker volume)
IMAGE_MAX_DIMENSION=2048             # Max px before LLM submission (saves API cost)
IMAGE_THUMBNAIL_SIZES=200,600       # Thumbnail widths to generate
IMAGE_MAX_SIZE_MB=10                 # Max upload file size
LLM_MODEL_PRIMARY=gemini-2.5-flash  # Override primary model
LLM_MODEL_FALLBACK=gpt-4o           # Override fallback model
LLM_MAX_RETRIES=2                   # Retry count for LLM calls
```

## Installation

```bash
# Navigate to backend workspace
cd itemize-graphql

# Core LLM integration
pnpm add ai@^6.0.145 @ai-sdk/google@^3.0.57 @ai-sdk/openai@^3.0.50

# Image processing
pnpm add sharp@^0.34.5

# Update existing dependency
pnpm update @fastify/multipart

# Dev dependencies (sharp 0.34+ ships its own types — @types/sharp not needed)
```

```yaml
# Add to docker-compose volumes for image persistence:
services:
  graphql:
    volumes:
      - image-data:/app/data/images

  gateway:  # nginx
    volumes:
      - image-data:/app/data/images:ro

volumes:
  image-data:
```

## Frontend Dependencies (itemize-web)

```bash
cd itemize-web

# Likely NO new dependencies needed for v1:
# - <input type="file" accept="image/*" capture="environment"> for camera
# - fetch + FormData for upload
# - Existing TanStack Query for mutation/polling
# - Existing Radix UI for the review dialog/form

# Optional: Drag-and-drop upload UX (defer to v1.1)
# pnpm add react-dropzone@^15.0.0
```

---

## Dependency Summary

### New Backend Dependencies (4 packages)

| Package | Size Impact | Required For |
|---------|------------|--------------|
| `ai` | ~180KB | LLM structured output via `generateText` + `Output.object()` |
| `@ai-sdk/google` | ~45KB | Gemini 2.5 Flash provider |
| `@ai-sdk/openai` | ~50KB | GPT-4o fallback provider |
| `sharp` | ~25MB (native binary) | Image crop/resize/thumbnail/metadata |

### New Infrastructure
| Service | Purpose |
|---------|---------|
| Docker volume (`image-data`) | Persistent image storage, shared between graphql and gateway |

### New Frontend Dependencies
None required for v1.

### Future Dependencies (deferred — install when needed)
| Package | Version | Trigger |
|---------|---------|---------|
| `@aws-sdk/client-s3` | ^3.1023.0 | Multi-server deployment or CDN integration |
| `@aws-sdk/s3-request-presigner` | ^3.1023.0 | Direct browser-to-storage uploads |

---

## Version Compatibility Matrix

| New Dep | Requires | Project Has | Compatible? |
|---------|----------|-------------|-------------|
| `ai` ^6.0.145 | Node.js 18+ | Node.js 18+ | ✅ |
| `ai` ^6.0.145 | Zod `^3.25.76 \|\| ^4.1.8` | Zod `^4.1.12` | ✅ |
| `@ai-sdk/google` ^3.0.57 | Zod `^3.25.76 \|\| ^4.1.8` | Zod `^4.1.12` | ✅ |
| `@ai-sdk/openai` ^3.0.50 | Zod `^3.25.76 \|\| ^4.1.8` | Zod `^4.1.12` | ✅ |
| `sharp` ^0.34.5 | Node.js `^18.17.0 \|\| ^20.3.0 \|\| >=21.0.0` | Node.js 18+ | ✅ (verify minor ≥18.17) |

---

## Sources

| Claim | Source | Confidence |
|-------|--------|------------|
| AI SDK v6.0.145 supports Zod 4 (`^4.1.8`) | npm registry peer dependencies, verified | HIGH |
| AI SDK `generateObject` is **deprecated** in v6 | GitHub source: `generate-object.ts` JSDoc `@deprecated` annotation | HIGH |
| AI SDK v6 pattern: `generateText` + `Output.object()` | GitHub source: `output.ts`, npm README examples | HIGH |
| AI SDK supports image input via `ImagePart` content type | GitHub source: `language-model-v4-prompt.ts` — `image-data` and `image-url` types | HIGH |
| All AI SDK providers peer-depend on `zod ^3.25.76 \|\| ^4.1.8` | npm registry, verified for all three providers | HIGH |
| AI SDK v7 is in beta (v7.0.0-beta.62) | npm registry version list | HIGH |
| sharp 0.34.5 is current stable, 0.35.0-rc.0 is next | npm registry dist-tags, verified | HIGH |
| sharp `.extract({ left, top, width, height })` API | GitHub source: `resize.js`, verified with JSDoc | HIGH |
| sharp requires Node.js `^18.17.0 \|\| ^20.3.0 \|\| >=21.0.0` | npm registry engines field | HIGH |
| sharp `.metadata()` includes EXIF data extraction | GitHub source: `input.js` | HIGH |
| MinIO Docker image available and current | Docker Hub API, verified latest tag 2025-09-07 | HIGH |
| @aws-sdk/client-s3 at v3.1023.0 | npm registry, verified | HIGH |
| Gemini 2.5 Flash bounding box support | Training data + Google AI documentation references | MEDIUM |
| Gemini 2.5 Flash pricing ~$0.15/1M input tokens | Training data, may have changed | LOW |
| Claude lacks native bounding box output | Training data, Anthropic docs | MEDIUM |
| LLM-native segmentation viability for household items | Inference from vision model capabilities, not empirical | MEDIUM |

**Key uncertainty:** The LLM-native segmentation approach (using Gemini bounding boxes instead of SAM/YOLO) is the highest-risk recommendation. It should work well for clearly separated items on a table/shelf but may struggle with overlapping or densely packed items. **Recommend a spike/prototype early in implementation to validate bounding box quality before committing to this approach.** If quality is insufficient, the fallback is adding a Replicate API call for SAM 2 segmentation — the sharp cropping code remains the same.
