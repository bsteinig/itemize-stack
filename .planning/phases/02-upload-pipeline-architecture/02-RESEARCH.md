# Phase 2: Upload & Pipeline Architecture - Research

**Researched:** 2026-04-05
**Domain:** Image upload (multipart), pipeline state management, client-side camera/file capture
**Confidence:** HIGH

## Summary

Phase 2 builds a complete image ingestion frontend (camera capture, file upload, preview, progress) and a backend pipeline that receives the image, validates it, stores the original, and generates variants. The backend already has all the heavy infrastructure from Phase 1: `@fastify/multipart` for file handling, Sharp 0.34.5 for image processing (with HEIC support verified), `StorageProvider` abstraction, `processImageVariants()`, and the `entity_images` table. The frontend has established patterns for file uploads (drag-and-drop in `ImportModal`, `fetch` with `credentials: 'include'` for REST calls, TanStack Query mutations for state management).

The primary new work is: (1) a `pipeline_runs` Drizzle table + migration, (2) a new `/api/ingest` multipart upload route that orchestrates the pipeline, (3) a new `/ingest` frontend page with camera capture, file picker, drag-and-drop, preview, and progress UI. The synchronous processing model (10-28s in-request) keeps the architecture simple — no WebSocket/SSE/polling needed for Phase 2.

**Primary recommendation:** Use `XMLHttpRequest` with `upload.onprogress` for upload progress tracking (fetch API does not support upload progress), the existing `@fastify/multipart` for receiving the file, and a simple synchronous pipeline service that coordinates validation → store original → generate variants → persist DB records, updating `pipeline_runs` at each stage.

<user_constraints>

## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Dedicated page (e.g., `/ingest`) for the full photo-to-inventory workflow — not a modal or sidebar action
- **D-02:** Two explicit buttons — "Take Photo" (camera capture) and "Upload File" (file picker), side by side
- **D-03:** Drag-and-drop support on desktop, following the existing `ImportModal` pattern
- **D-04:** 10MB maximum file size — covers most phone photos (2-8MB typical)
- **D-05:** Inline preview replaces the upload area on the same page, with a "Submit" button below
- **D-06:** Spinner with percentage text for upload progress — "Uploading... 67%"
- **D-07:** User can remove/replace the selected image before submitting
- **D-08:** After submission, user stays on upload page with inline pipeline progress ("Processing... Generating variants...")
- **D-09:** Dedicated `pipeline_runs` table — tracks each ingestion session with status, stage, timestamps, and error info
- **D-10:** Synchronous in-request processing — upload endpoint blocks until processing completes (10-28s acceptable based on POC)
- **D-11:** Pipeline stages at agent's discretion — define stages appropriate for Phase 2's validate → store → generate variants scope
- **D-12:** Original image saved immediately on upload — variants can be regenerated from it if processing fails later (PIPE-03 compliance)
- **D-13:** Inline error on upload page with clear message and "Try Again" option
- **D-14:** Client-side validation before upload — check format (JPEG, PNG, WebP, HEIC) and size (≤10MB) in the browser, reject immediately without uploading
- **D-15:** Manual retry on pipeline failure — show error with "Try Again" button, no auto-retry
- **D-16:** Specific, helpful error messages — e.g., "This image is 15MB. Maximum size is 10MB." or "HEIC files from iPhones are supported, but this file appears corrupt."

### Agent's Discretion
- Pipeline stage names and granularity for Phase 2
- Upload page layout and visual design
- Exact progress text/states during pipeline processing
- HTTP endpoint design (REST route vs GraphQL mutation for upload)
- HEIC-to-JPEG/WebP server-side conversion approach
- Whether to show image metadata (dimensions, size) in preview
- Error message copy for each specific failure case

### Deferred Ideas (OUT OF SCOPE)
- Batch/multi-image upload in one session — v2 requirement (BTCH-01, BTCH-02)
- Image quality warnings (blurry, dark) before processing — v2 requirement (QUAL-03)
- EXIF GPS data extraction for location inference — v2 requirement (QUAL-02)
- WebSocket/SSE for real-time pipeline progress — can upgrade from polling if synchronous approach feels too slow

</user_constraints>

<phase_requirements>

## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| UPLD-01 | User can capture image via device camera in the app | HTML `<input type="file" accept="image/*" capture="environment">` on mobile triggers camera directly. Desktop falls back to file picker — this is the standard browser pattern, no additional library needed. |
| UPLD-02 | User can upload image file from device storage | Standard `<input type="file" accept="image/jpeg,image/png,image/webp,image/heic,image/heif">` — existing `ImportModal` pattern provides drag-and-drop reference. |
| UPLD-03 | User sees image preview before submitting for processing | `URL.createObjectURL(file)` for JPEG/PNG/WebP. HEIC requires special handling — most browsers cannot render HEIC natively, so show file metadata (name, size, type icon) instead of visual preview. |
| UPLD-04 | User sees upload progress indicator during image transfer | `XMLHttpRequest.upload.onprogress` — fetch API does NOT support upload progress. Wrap in a promise-based utility that exposes `onProgress(percent)`. Existing `Progress` component from Radix UI available. |
| UPLD-05 | Backend validates image format (JPEG, PNG, WebP, HEIC) and size limits | Server-side: `@fastify/multipart` `fileSize` limit + Sharp's `metadata()` to validate actual image format (not just MIME type). Client-side: check `file.type` and `file.size` before upload. |
| PIPE-02 | Backend processes entire pipeline (upload, segment, LLM extract) — no client-side ML | Phase 2 scope: validate → store original → generate variants. Synchronous in-request processing via a `PipelineService` function. LLM extraction deferred to Phase 3. |
| PIPE-03 | Pipeline persists intermediate state so failures don't require full re-processing | `pipeline_runs` table tracks current stage. Original image saved first (D-12). If variant generation fails, original is already stored — retry regenerates variants only. |

</phase_requirements>

## Standard Stack

### Core (Already Installed — No New Dependencies)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| @fastify/multipart | 9.3.0 | Multipart file upload handling | Already used in workspace-transfer.ts — direct precedent |
| sharp | 0.34.5 | Image validation, HEIC conversion, variant generation | Phase 1 foundation. HEIC input verified on this install. |
| drizzle-orm | 0.44.6 | Database schema + queries for pipeline_runs | Existing ORM, established migration pattern |
| zod | 4.1.12 | Validation schemas for upload input | Established pattern in src/validation/schemas.ts |
| uuid | 13.0.0 | ID generation for pipeline_runs and images | Existing pattern: `v4 as uuidv4` in resolvers |

### Frontend (Already Installed — No New Dependencies)

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| @tanstack/react-query | (installed) | Mutation state for upload + pipeline polling | Existing pattern in workspace-transfer hooks |
| @radix-ui/react-progress | (installed) | Progress bar component | Already exists at `components/ui/progress.tsx` |
| sonner | 2.0.7 | Toast notifications for errors | Existing notification pattern |
| @iconify/react | 6.0.2 | Icons for camera, upload, status | Existing icon system |

### No New Dependencies Required

This phase requires **zero new npm packages**. Everything needed is already installed and has established usage patterns in the codebase. This is a significant advantage — no dependency risk, no version research needed.

## Architecture Patterns

### Recommended Project Structure

```
itemize-graphql/src/
├── routes/
│   └── ingest.ts                    # NEW: POST /api/ingest upload endpoint
├── services/
│   ├── image-processing.ts          # EXISTING: processImageVariants()
│   ├── image-storage/               # EXISTING: StorageProvider
│   └── pipeline/
│       ├── types.ts                 # NEW: PipelineStage, PipelineStatus types
│       └── ingest-pipeline.ts       # NEW: runIngestPipeline() orchestrator
├── repo/
│   ├── entity-images.ts             # EXISTING: image CRUD
│   └── pipeline-runs.ts             # NEW: pipeline_runs CRUD
├── db/
│   └── schema.ts                    # MODIFIED: add pipelineRuns table
└── validation/
    └── schemas.ts                   # MODIFIED: add ingest validation schema

itemize-web/src/
├── routes/_app/_layout/
│   └── ingest.tsx                   # NEW: /ingest page route
├── components/ingest/
│   ├── upload-zone.tsx              # NEW: Camera/file/drag-drop upload area
│   ├── image-preview.tsx            # NEW: Preview with remove/replace
│   └── pipeline-progress.tsx        # NEW: Processing stage display
├── hooks/ingest/
│   └── use-ingest.ts               # NEW: Upload + pipeline mutation hooks
└── lib/
    └── upload-with-progress.ts      # NEW: XMLHttpRequest upload utility
```

### Pattern 1: Pipeline State Machine

**What:** A dedicated `pipeline_runs` table that tracks each ingestion session through defined stages with timestamps, designed for Phase 3 extensibility.

**When to use:** Every image upload creates a pipeline run that tracks progress.

**Pipeline stages for Phase 2:**

```typescript
// Pipeline stage enum — Phase 2 stages, extensible for Phase 3
const PIPELINE_STAGES = [
  'validating',       // Checking format, dimensions, file integrity
  'storing_original', // Saving raw upload via StorageProvider
  'generating_variants', // Sharp processing: thumbnail + display
  'completed',        // All done, ready for next phase
  'failed',           // Terminal error state
] as const;

type PipelineStage = typeof PIPELINE_STAGES[number];

// Status is derived from stage
type PipelineStatus = 'processing' | 'completed' | 'failed';
```

**Schema design (Drizzle):**

```typescript
export const pipelineRuns = pgTable('pipeline_runs', {
  id: text('id').primaryKey(),
  workspaceId: text('workspace_id')
    .notNull()
    .references(() => workspaces.id),
  createdById: text('created_by_id')
    .notNull()
    .references(() => users.id),
  status: text('status', { 
    enum: ['processing', 'completed', 'failed'] 
  }).notNull().default('processing'),
  currentStage: text('current_stage').notNull(),
  // Store the original image reference for PIPE-03 recovery
  sourceImageKey: text('source_image_key'),
  // Error tracking
  errorMessage: text('error_message'),
  errorStage: text('error_stage'),
  // Timestamps for performance tracking
  startedAt: timestamp('started_at', { mode: 'date', withTimezone: true })
    .notNull()
    .default(sql`now()`),
  completedAt: timestamp('completed_at', { mode: 'date', withTimezone: true }),
  // Phase 3 will add: extractedItemsCount, llmTokensUsed, etc.
  createdAt: timestamp('created_at', { mode: 'date', withTimezone: true })
    .notNull()
    .default(sql`now()`),
}, (table) => ({
  workspaceIdx: index('pipeline_runs_workspace_id_idx').on(table.workspaceId),
  createdByIdx: index('pipeline_runs_created_by_id_idx').on(table.createdById),
}));
```

### Pattern 2: Synchronous Upload-to-Pipeline REST Route

**What:** A single POST endpoint that receives the multipart upload and runs the entire pipeline synchronously before responding.

**When to use:** For Phase 2's 10-28s processing window. No WebSocket/polling complexity needed.

**Recommendation:** Use REST (`POST /api/ingest`) not GraphQL. Rationale:
1. GraphQL mutations are not designed for multipart file uploads
2. The existing workspace-transfer.ts sets the precedent for REST file upload routes
3. `@fastify/multipart` integrates directly with Fastify routes
4. The response can include the full pipeline result

```typescript
// Route pattern following workspace-transfer.ts precedent
export async function ingestRoutes(fastify: FastifyInstance) {
  await fastify.register(multipart, {
    limits: {
      fileSize: 10 * 1024 * 1024, // 10MB — D-04
    },
  });

  fastify.post('/api/ingest', async (request, reply) => {
    // 1. Auth check (same pattern as workspace-transfer.ts)
    const session = await auth.api.getSession({ headers: request.headers });
    if (!session?.user) {
      return reply.status(401).send({ error: 'Unauthorized', code: 'AUTH_REQUIRED' });
    }

    // 2. Parse multipart — get file + workspaceId field
    const data = await request.file();
    if (!data) {
      return reply.status(400).send({ error: 'No file uploaded', code: 'NO_FILE' });
    }

    // 3. Read file buffer (same pattern as workspace-transfer.ts)
    const chunks: Buffer[] = [];
    for await (const chunk of data.file) {
      chunks.push(chunk);
    }
    const buffer = Buffer.concat(chunks);

    // 4. Extract workspaceId from form fields
    const workspaceIdField = data.fields.workspaceId;
    const workspaceId = workspaceIdField && 'value' in workspaceIdField 
      ? String(workspaceIdField.value) : undefined;

    // 5. Verify workspace membership
    // 6. Run pipeline synchronously
    // 7. Return pipeline result
  });
}
```

### Pattern 3: XMLHttpRequest Upload with Progress

**What:** A utility function that wraps XMLHttpRequest for file uploads, providing progress callbacks compatible with React state.

**Why not fetch:** The Fetch API does NOT support upload progress monitoring. `ReadableStream` on request bodies is not widely supported, and `fetch` provides no `upload.onprogress` equivalent. This is a well-known browser limitation.

```typescript
// itemize-web/src/lib/upload-with-progress.ts
interface UploadOptions {
  url: string;
  formData: FormData;
  onProgress?: (percent: number) => void;
  signal?: AbortSignal;
}

interface UploadResult<T> {
  status: number;
  data: T;
}

export function uploadWithProgress<T>(options: UploadOptions): Promise<UploadResult<T>> {
  return new Promise((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    
    xhr.upload.addEventListener('progress', (event) => {
      if (event.lengthComputable && options.onProgress) {
        const percent = Math.round((event.loaded / event.total) * 100);
        options.onProgress(percent);
      }
    });

    xhr.addEventListener('load', () => {
      try {
        const data = JSON.parse(xhr.responseText);
        if (xhr.status >= 200 && xhr.status < 300) {
          resolve({ status: xhr.status, data });
        } else {
          reject(new UploadError(data.error || 'Upload failed', data.code, xhr.status));
        }
      } catch {
        reject(new Error('Invalid server response'));
      }
    });

    xhr.addEventListener('error', () => reject(new Error('Network error')));
    xhr.addEventListener('abort', () => reject(new Error('Upload cancelled')));

    // AbortSignal support
    if (options.signal) {
      options.signal.addEventListener('abort', () => xhr.abort());
    }

    xhr.open('POST', options.url);
    xhr.withCredentials = true; // Send session cookies
    xhr.send(options.formData);
  });
}
```

### Pattern 4: Camera Capture via HTML Input

**What:** Native HTML `<input>` with `capture` attribute for mobile camera access. No third-party camera library needed.

**How it works:**
- `<input type="file" accept="image/*" capture="environment">` → opens rear camera on mobile
- On desktop, `capture` attribute is ignored → opens file picker (graceful degradation)
- "Take Photo" button triggers this input; "Upload File" button triggers a separate input without `capture`
- Both produce a `File` object, feeding into the same preview/upload flow

```typescript
// Camera input (mobile: opens camera, desktop: opens file picker)
<input
  ref={cameraInputRef}
  type="file"
  accept="image/*"
  capture="environment"
  onChange={handleFileSelect}
  className="hidden"
/>

// File input (always opens file picker)
<input
  ref={fileInputRef}
  type="file"
  accept="image/jpeg,image/png,image/webp,image/heic,image/heif"
  onChange={handleFileSelect}
  className="hidden"
/>
```

### Pattern 5: Client-Side Validation Before Upload

**What:** Validate file type and size in the browser before initiating the upload, providing instant feedback.

```typescript
const ALLOWED_TYPES = new Set([
  'image/jpeg', 'image/png', 'image/webp', 
  'image/heic', 'image/heif',
]);
const MAX_SIZE_BYTES = 10 * 1024 * 1024; // 10MB

function validateFile(file: File): { valid: boolean; error?: string } {
  // Size check
  if (file.size > MAX_SIZE_BYTES) {
    const sizeMB = (file.size / 1024 / 1024).toFixed(1);
    return { valid: false, error: `This image is ${sizeMB}MB. Maximum size is 10MB.` };
  }

  // Type check — note: HEIC files from iOS may report as '' or 'application/octet-stream'
  const type = file.type.toLowerCase();
  const ext = file.name.toLowerCase().split('.').pop();
  const isHeic = ext === 'heic' || ext === 'heif';
  
  if (!ALLOWED_TYPES.has(type) && !isHeic) {
    return { 
      valid: false, 
      error: `Unsupported format: ${type || 'unknown'}. Supported: JPEG, PNG, WebP, HEIC.` 
    };
  }

  return { valid: true };
}
```

### Anti-Patterns to Avoid

- **Don't use fetch for upload progress:** `fetch()` has no upload progress API. You'll end up with no progress reporting or a fake progress bar.
- **Don't register `@fastify/multipart` globally:** It's already registered on the workspace-transfer route scope. Register it per-route-plugin to avoid conflicts. Each `fastify.register(multipart, ...)` call is scoped to its encapsulated context.
- **Don't use GraphQL for file uploads:** The codebase pattern is REST for file operations (workspace-transfer.ts, images.ts). GraphQL mutations don't handle multipart well without additional plugins.
- **Don't skip server-side validation:** Client-side validation is a UX enhancement, not a security measure. The backend MUST validate independently.
- **Don't use `URL.createObjectURL` for HEIC preview:** Most browsers cannot render HEIC. Check file type and show a placeholder icon for HEIC files instead.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| File upload with progress | Custom streaming implementation | `XMLHttpRequest.upload.onprogress` | Battle-tested browser API, works everywhere |
| Image format detection | MIME sniffing from bytes | `sharp(buffer).metadata()` | Sharp uses libvips which reads actual file headers, handles all edge cases |
| HEIC conversion | Custom decoder library | `sharp(buffer).webp()` | Sharp 0.34.5 has HEIC input support (verified on this install). Just pipe HEIC through Sharp like any other format. |
| Camera capture | getUserMedia + MediaRecorder | `<input capture="environment">` | Standard HTML attribute, works on all mobile browsers, zero JavaScript needed |
| Multipart parsing | Custom body parser | `@fastify/multipart` | Already a dependency, handles streaming, limits, field parsing |
| Progress bar UI | Custom animated div | `@radix-ui/react-progress` | Already installed at `components/ui/progress.tsx` |
| UUID generation | Custom ID scheme | `uuid.v4()` | Existing pattern throughout resolvers |
| DB migrations | Manual SQL | `drizzle-kit generate` + `drizzle-kit migrate` | Established migration workflow (3 migrations exist) |

**Key insight:** This phase is almost entirely about wiring existing pieces together. Phase 1 built all the image processing infrastructure. The workspace-transfer route provides the exact file upload pattern. The frontend `ImportModal` provides the drag-and-drop pattern. The new work is creating the pipeline orchestrator and the ingest page UI.

## Common Pitfalls

### Pitfall 1: HEIC MIME Type Detection
**What goes wrong:** iOS HEIC files often report `file.type` as `""` (empty string) or `"application/octet-stream"` in the browser, causing client-side validation to reject valid images.
**Why it happens:** Browsers have inconsistent HEIC MIME type reporting. Safari may report `image/heic` correctly, but Chrome and Firefox may not.
**How to avoid:** Check file extension (`.heic`, `.heif`) in ADDITION to MIME type. Accept files where either the MIME type matches OR the extension is `.heic`/`.heif`.
**Warning signs:** "Unsupported format" errors on iPhone photos that are clearly valid images.

### Pitfall 2: @fastify/multipart Double Registration
**What goes wrong:** Fastify throws `FST_ERR_DEC_ALREADY_PRESENT` or silently uses wrong config if multipart is registered at both global and route plugin scope.
**Why it happens:** `workspace-transfer.ts` already registers multipart with its own `fileSize: 100MB` limit. A new route registering multipart with `fileSize: 10MB` could conflict.
**How to avoid:** Register multipart inside each route plugin's scope (Fastify's encapsulation model handles this). Each `fastify.register(fn)` creates an isolated context. The existing workspace-transfer.ts already does this correctly.
**Warning signs:** File size limits not applying correctly, or cryptic Fastify plugin errors on startup.

### Pitfall 3: Missing `withCredentials` on XMLHttpRequest
**What goes wrong:** Upload returns 401 even though the user is logged in.
**Why it happens:** `XMLHttpRequest` does not send cookies by default for cross-origin requests. Even same-origin requests may need `withCredentials = true` to send session cookies depending on configuration.
**How to avoid:** Always set `xhr.withCredentials = true` in the upload utility. This matches the `credentials: 'include'` pattern used in the existing `fetch` calls.
**Warning signs:** Uploads work in one browser but not another, or work locally but not through nginx proxy.

### Pitfall 4: Buffer Memory for Large Files
**What goes wrong:** Reading the entire 10MB file into a Buffer in memory on the backend can cause memory pressure under concurrent uploads.
**Why it happens:** The `chunks.push(chunk); Buffer.concat(chunks)` pattern (used in workspace-transfer.ts) loads the full file into RAM.
**How to avoid:** For Phase 2 (single-user app, single image), this is acceptable. The 10MB limit keeps memory usage bounded. BUT — save the original to disk (StorageProvider) ASAP, then read from disk for variant generation. Don't hold the buffer longer than needed.
**Warning signs:** Not a Phase 2 concern at current scale, but important if batch upload is added later.

### Pitfall 5: HEIC Preview in Browser
**What goes wrong:** Trying to display an HEIC image preview using `URL.createObjectURL()` shows a broken image.
**Why it happens:** Chrome and Firefox do not support HEIC rendering. Only Safari on macOS/iOS renders HEIC natively.
**How to avoid:** Detect HEIC files and show a placeholder (file icon + filename + size) instead of an image preview. Alternatively, do a quick server roundtrip for a preview thumbnail, but this adds complexity — recommend the placeholder approach for Phase 2.
**Warning signs:** Broken image icon on the preview area for iPhone photos.

### Pitfall 6: Fastify Request Timeout for Long Pipeline
**What goes wrong:** The synchronous pipeline (10-28s) may exceed Fastify's default connection timeout, causing the client to see a timeout error even though processing completed.
**Why it happens:** Fastify/Node.js defaults to 0 (no timeout) but nginx has default `proxy_read_timeout 60s`. The current nginx config doesn't explicitly set this for the API location.
**How to avoid:** Verify nginx `proxy_read_timeout` is adequate (current config uses defaults which is 60s — sufficient for 28s pipeline). If adding a timeout setting, set to 60s+ for the ingest route.
**Warning signs:** Uploads fail intermittently with 504 Gateway Timeout, especially for larger images.

## Code Examples

### Upload Route Registration (follows workspace-transfer.ts pattern)

```typescript
// itemize-graphql/src/routes/ingest.ts
import { FastifyInstance } from 'fastify';
import multipart from '@fastify/multipart';
import { auth } from '../auth.js';
import { findWorkspaceMemberByWorkspaceAndUser } from '../repo/workspaceMembers.js';
import { runIngestPipeline } from '../services/pipeline/ingest-pipeline.js';

export async function ingestRoutes(fastify: FastifyInstance) {
  await fastify.register(multipart, {
    limits: { fileSize: 10 * 1024 * 1024 }, // 10MB
  });

  fastify.post<{
    // Response type for TypeScript
  }>('/api/ingest', async (request, reply) => {
    // Auth: session cookie check
    const session = await auth.api.getSession({ headers: request.headers });
    if (!session?.user) {
      return reply.status(401).send({ error: 'Unauthorized', code: 'AUTH_REQUIRED' });
    }

    // Parse multipart
    const data = await request.file();
    if (!data) {
      return reply.status(400).send({ error: 'No file uploaded', code: 'NO_FILE' });
    }

    // Read file buffer
    const chunks: Buffer[] = [];
    for await (const chunk of data.file) {
      chunks.push(chunk);
    }
    const buffer = Buffer.concat(chunks);

    // Check if file was truncated (exceeded size limit)
    if (data.file.truncated) {
      return reply.status(413).send({
        error: 'File too large',
        code: 'FILE_TOO_LARGE',
        message: 'Maximum file size is 10MB.',
      });
    }

    // Extract workspaceId from form fields
    const workspaceIdField = data.fields.workspaceId;
    const workspaceId = workspaceIdField && 'value' in workspaceIdField
      ? String(workspaceIdField.value) : undefined;

    if (!workspaceId) {
      return reply.status(400).send({ error: 'Missing workspaceId', code: 'MISSING_WORKSPACE_ID' });
    }

    // Verify workspace access
    const membership = await findWorkspaceMemberByWorkspaceAndUser(workspaceId, session.user.id);
    if (!membership) {
      return reply.status(403).send({ error: 'Forbidden', code: 'NO_WORKSPACE_ACCESS' });
    }

    // Run pipeline synchronously
    try {
      const result = await runIngestPipeline({
        buffer,
        filename: data.filename,
        mimeType: data.mimetype,
        workspaceId,
        userId: session.user.id,
        logger: request.log,
      });

      return reply.status(200).send(result);
    } catch (error) {
      request.log.error(error, 'Ingest pipeline failed');
      return reply.status(500).send({
        error: 'Processing failed',
        code: 'PIPELINE_ERROR',
        message: error instanceof Error ? error.message : 'Unknown error',
      });
    }
  });
}
```

### Pipeline Service (orchestration)

```typescript
// itemize-graphql/src/services/pipeline/ingest-pipeline.ts
import { v4 as uuidv4 } from 'uuid';
import sharp from 'sharp';
import { getStorageProvider } from '../image-storage/index.js';
import { processImageVariants } from '../image-processing.js';
import { createEntityImage } from '../../repo/entity-images.js';
import { createPipelineRun, updatePipelineRun } from '../../repo/pipeline-runs.js';

const ALLOWED_FORMATS = new Set(['jpeg', 'png', 'webp', 'heif']);

export async function runIngestPipeline(input: {
  buffer: Buffer;
  filename: string;
  mimeType: string;
  workspaceId: string;
  userId: string;
  logger: any;
}) {
  const pipelineId = uuidv4();
  const imageId = uuidv4();

  // Create pipeline run record
  await createPipelineRun({
    id: pipelineId,
    workspaceId: input.workspaceId,
    createdById: input.userId,
    status: 'processing',
    currentStage: 'validating',
  });

  try {
    // Stage 1: Validate
    const metadata = await sharp(input.buffer).metadata();
    if (!metadata.format || !ALLOWED_FORMATS.has(metadata.format)) {
      throw new PipelineError('Unsupported image format', 'validating');
    }

    // Stage 2: Store original
    await updatePipelineRun(pipelineId, { currentStage: 'storing_original' });
    const storageKey = `${input.workspaceId}/ingest/${imageId}`;
    const storage = getStorageProvider();
    // Store raw upload as-is for PIPE-03 recovery
    await storage.store(`${storageKey}-original-raw`, input.buffer, input.mimeType);
    await updatePipelineRun(pipelineId, { sourceImageKey: `${storageKey}-original-raw` });

    // Stage 3: Generate variants
    await updatePipelineRun(pipelineId, { currentStage: 'generating_variants' });
    const variants = await processImageVariants(input.buffer);
    
    // Store all variants
    for (const variant of variants) {
      await storage.store(
        `${storageKey}-${variant.variant}.webp`,
        variant.buffer,
        variant.mimeType
      );
    }

    // Stage 4: Persist DB records
    const originalVariant = variants.find(v => v.variant === 'original')!;
    // Note: entityType/entityId will be linked in Phase 4 when items are created
    // For now, store as a pipeline-associated image
    await createEntityImage({
      id: imageId,
      entityType: 'item', // placeholder — updated when items are created
      entityId: pipelineId, // use pipeline ID as placeholder entity
      workspaceId: input.workspaceId,
      filename: input.filename,
      storageKey,
      mimeType: 'image/webp',
      sizeBytes: originalVariant.sizeBytes,
      width: originalVariant.width,
      height: originalVariant.height,
      isPrimary: true,
      provenance: 'user_upload',
      sortOrder: 0,
      createdById: input.userId,
    });

    // Complete
    await updatePipelineRun(pipelineId, {
      status: 'completed',
      currentStage: 'completed',
      completedAt: new Date(),
    });

    return {
      pipelineRunId: pipelineId,
      imageId,
      status: 'completed',
      width: originalVariant.width,
      height: originalVariant.height,
    };
  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : 'Unknown error';
    const errorStage = error instanceof PipelineError ? error.stage : 'unknown';
    
    await updatePipelineRun(pipelineId, {
      status: 'failed',
      errorMessage,
      errorStage,
    });

    throw error;
  }
}
```

### Frontend Upload Hook Pattern

```typescript
// itemize-web/src/hooks/ingest/use-ingest.ts
import { useMutation } from '@tanstack/react-query';
import { useState } from 'react';
import { uploadWithProgress } from '@/lib/upload-with-progress';

interface IngestResult {
  pipelineRunId: string;
  imageId: string;
  status: string;
  width: number;
  height: number;
}

export function useIngestUpload() {
  const [uploadProgress, setUploadProgress] = useState<number>(0);

  const mutation = useMutation({
    mutationFn: async ({ file, workspaceId }: { file: File; workspaceId: string }) => {
      setUploadProgress(0);
      const formData = new FormData();
      formData.append('file', file);
      formData.append('workspaceId', workspaceId);

      const result = await uploadWithProgress<IngestResult>({
        url: '/api/ingest',
        formData,
        onProgress: setUploadProgress,
      });
      
      return result.data;
    },
    onSettled: () => setUploadProgress(0),
  });

  return {
    ...mutation,
    uploadProgress,
  };
}
```

### TanStack Router Page (follows existing pattern)

```typescript
// itemize-web/src/routes/_app/_layout/ingest.tsx
import { createFileRoute } from '@tanstack/react-router';

export const Route = createFileRoute('/_app/_layout/ingest')({
  component: IngestPage,
});

function IngestPage() {
  // Page implementation...
}
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `fetch` for upload + fake progress bar | `XMLHttpRequest.upload.onprogress` | Always been this way — fetch never added upload progress | Must use XHR for real progress |
| `getUserMedia()` for camera | `<input capture>` HTML attribute | HTML5 media capture spec, widely supported since 2018+ | Zero JS needed for camera on mobile |
| Base64 inline preview | `URL.createObjectURL(file)` | Modern pattern | No encoding overhead, automatic cleanup |
| Custom multipart parsers | `@fastify/multipart` (busboy under hood) | Established Fastify pattern | Already a project dependency |

**Not deprecated, but watch for:**
- `ReadableStream` upload progress in fetch API is a proposal but NOT implemented in any browser as of 2025. Don't rely on it.

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Vitest 3.2.4 (backend), Vitest 3.0.5 (frontend) |
| Config file | `itemize-graphql/vitest.config.ts` |
| Quick run command | `cd itemize-graphql && pnpm test:unit` |
| Full suite command | `cd itemize-graphql && pnpm test` |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| UPLD-01 | Camera capture input renders with correct attributes | manual-only | N/A — requires mobile device camera | ❌ Manual verification |
| UPLD-02 | File upload input accepts correct formats | unit | `cd itemize-graphql && pnpm vitest run tests/integration/routes/ingest.test.ts -x` | ❌ Wave 0 |
| UPLD-03 | Image preview displays after file selection | manual-only | N/A — visual UI behavior | ❌ Manual verification |
| UPLD-04 | Upload progress tracked via XHR | unit | `cd itemize-web && pnpm vitest run src/lib/upload-with-progress.test.ts -x` | ❌ Wave 0 |
| UPLD-05 | Backend validates format and size | integration | `cd itemize-graphql && pnpm vitest run tests/integration/routes/ingest.test.ts -x` | ❌ Wave 0 |
| PIPE-02 | Pipeline runs validate → store → generate | integration | `cd itemize-graphql && pnpm vitest run tests/integration/routes/ingest.test.ts -x` | ❌ Wave 0 |
| PIPE-03 | Pipeline persists intermediate state, original survives failure | unit | `cd itemize-graphql && pnpm vitest run tests/unit/pipeline.test.ts -x` | ❌ Wave 0 |

### Sampling Rate
- **Per task commit:** `cd itemize-graphql && pnpm test:unit`
- **Per wave merge:** `cd itemize-graphql && pnpm test`
- **Phase gate:** Full suite green before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `tests/integration/routes/ingest.test.ts` — covers UPLD-02, UPLD-05, PIPE-02 (auth, validation, pipeline integration)
- [ ] `tests/unit/pipeline.test.ts` — covers PIPE-03 (pipeline state persistence, failure recovery)
- [ ] `itemize-web/src/lib/upload-with-progress.test.ts` — covers UPLD-04 (XHR progress wrapper)

## Open Questions

1. **entityType/entityId for pipeline-stage images**
   - What we know: `entity_images` requires `entityType` and `entityId`. During upload, no item entity exists yet (items are created in Phase 4 after review).
   - What's unclear: What should `entityId` reference before items are created?
   - Recommendation: Use `pipelineRunId` as a temporary `entityId` with `entityType: 'item'` as placeholder. Phase 3/4 will update the record when actual items are created from pipeline results. Alternative: add a nullable `pipelineRunId` column to `entity_images` and leave `entityId` nullable until item creation. The planner should decide which approach fits better with Phase 3's needs.

2. **Storage key namespace for ingest images vs entity images**
   - What we know: Phase 1 uses `{workspaceId}/{entityType}/{entityId}/{imageId}` for storage keys.
   - What's unclear: Ingest images don't have an entity yet.
   - Recommendation: Use `{workspaceId}/ingest/{pipelineRunId}/{imageId}` for ingest storage keys. This keeps them separate from entity-linked images and makes cleanup easy.

## Sources

### Primary (HIGH confidence)
- **Codebase inspection** — `workspace-transfer.ts`, `import-modal.tsx`, `image-processing.ts`, `local-provider.ts`, `images.ts`, `schema.ts`, `env.ts`, `index.ts` — all directly examined
- **Sharp 0.34.5 format matrix** — verified HEIC input/output support via `sharp.format` on installed binary
- **@fastify/multipart 9.3.0** — API patterns verified from existing codebase usage
- **nginx gateway config** — `client_max_body_size 100M` verified, `proxy_buffering off` confirmed

### Secondary (MEDIUM confidence)
- **XMLHttpRequest upload progress** — universally supported browser API, well-documented in MDN. Fetch API's lack of upload progress is a known, documented limitation.
- **HTML `capture` attribute** — standard HTML media capture API, well-supported on mobile browsers (iOS Safari 11+, Android Chrome 60+)
- **HEIC MIME type inconsistency** — known browser behavior documented across multiple sources. Chrome/Firefox may not report `image/heic` for HEIC files.

### Tertiary (LOW confidence)
- None — all findings are either from direct codebase inspection or well-established browser APIs.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — zero new dependencies, all verified from codebase
- Architecture: HIGH — patterns directly derived from existing workspace-transfer and Phase 1 code
- Pitfalls: HIGH — based on known browser limitations and Fastify plugin behavior verified in codebase

**Research date:** 2026-04-05
**Valid until:** 2026-05-05 (stable — no fast-moving dependencies)
