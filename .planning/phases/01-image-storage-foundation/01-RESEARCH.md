# Phase 1: Image Storage Foundation - Research

**Researched:** 2025-07-13
**Domain:** Image storage, processing, serving, and display in a Fastify/React/PostgreSQL stack
**Confidence:** HIGH

## Summary

Phase 1 introduces image storage and display for entities in the Itemize inventory app. The codebase has well-established patterns for every layer: Drizzle ORM schema → repository functions → DataLoaders → GraphQL resolvers → React Query hooks → components. The image system follows these exact patterns, adding a new `entity_images` table, a file-based storage service with S3-ready abstraction, an auth-gated Fastify route for serving, and a display component on the item detail page.

Sharp 0.34.5 is already validated in the POC (`scripts/image-poc/`) for image processing. The storage layer writes to `./data/images/` (already gitignored under `data/`). Images are served via a new `/api/images/:id/:variant` Fastify route that checks session auth and streams files. The frontend fetches image URLs through GraphQL (returning URL paths) and renders them with standard `<img>` tags.

**Primary recommendation:** Follow all existing codebase patterns exactly (repo → loader → resolver → hook → component). Use WebP as the output format for generated variants (superior compression, universal browser support). Implement a `StorageProvider` interface with `LocalStorageProvider` to make the S3 swap trivial later.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions
- **D-01:** Images appear only on the **item detail page** in Phase 1 — no images in list/table views
- **D-02:** Images are shown at the **top of the Metadata card**, before metadata fields
- **D-03:** When an item has no images, the Metadata card shows as-is — **no placeholder or empty state**
- **D-04:** **Multiple images per entity** — schema supports a gallery from the start
- **D-05:** **Explicit `primary` flag** — one image per entity marked as primary, shown as the representative image in the Metadata card
- **D-06:** **Schema for all three entity types** (items, categories, locations), but **UI only for items** in Phase 1
- **D-07:** **Track image provenance** — the entity_images table records where each image came from (e.g., "user_upload", "ai_extraction") for future display/filtering
- **D-08:** **Local filesystem** for v1 — images stored at a local path (e.g., `./data/images/`), gitignored
- **D-09:** **Auth-gated Fastify route** for serving — session cookie required, no presigned URLs for v1
- **D-10:** **Storage abstraction layer** — design so S3-compatible backends can be swapped in later without changing callers
- **D-11:** S3/MinIO deferred — will be added when moving to production or when presigned URLs become necessary
- **D-12:** **Two generated variants** — thumbnail (~200px max dimension) + display (~800px max dimension)
- **D-13:** **Original image always retained** alongside generated variants (for future regeneration)
- **D-14:** **Preserve aspect ratio** — fit within max dimensions, no cropping
- **D-15:** Output format at **agent's discretion** (researcher/planner decide based on browser support and compression)

### Agent's Discretion
- Output image format (WebP, JPEG, etc.)
- Exact thumbnail and display dimensions
- File path structure on disk (flat vs nested by entity type/workspace)
- Database migration strategy (new table vs alter existing)
- Error handling for corrupt/unreadable images
- Loading skeleton or spinner design while images load

### Deferred Ideas (OUT OF SCOPE)
- Gallery/carousel view for multiple images on entity detail pages — future UI enhancement
- Image display in list/table views (thumbnails in name column) — likely Phase 4 or beyond
- Category and location image UI — after item images are proven
- S3/MinIO object storage — production deployment concern
- Presigned URLs — when S3 is introduced
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| IMGS-01 | System stores cropped thumbnail images associated with created items | Sharp variant generation (thumbnail ~200px, display ~800px), `entity_images` table with entity_type/entity_id polymorphic relationship, `LocalStorageProvider` writing to `./data/images/` |
| IMGS-02 | Item images display in existing inventory list and detail views | GraphQL `images` field on Item type resolved via DataLoader, React component at top of EntityMetadataCard, only detail page in Phase 1 per D-01 |
| IMGS-03 | Images served via presigned URLs (CDN-ready, not direct filesystem access) | Auth-gated Fastify route at `/api/images/:id/:variant`, session cookie check via Better Auth, Content-Type headers, cache-control headers for CDN readiness |
| IMGS-04 | Entity images table supports items, categories, and locations (foundational schema) | Polymorphic `entity_type` + `entity_id` pattern (matching existing `tagInstances` and `recentViews` tables), schema covers all three entity types, UI only for items |
</phase_requirements>

## Standard Stack

### Core
| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| sharp | 0.34.5 | Image processing (resize, format conversion, variant generation) | Already validated in POC. Industry standard for Node.js image processing. Backed by libvips — 4-8x faster than ImageMagick. |
| drizzle-orm | 0.44.6 | Database schema, migrations, queries for entity_images table | Already in use. Schema-first, TypeScript-native ORM. |
| fastify | 5.6.1 | Auth-gated image serving route | Already in use. Routes at `src/routes/`. |
| dataloader | 2.2.3 | Batch loading images by entity ID to prevent N+1 | Already in use. Standard pattern for all nested GraphQL fields. |

### Supporting
| Library | Version | Purpose | When to Use |
|---------|---------|---------|-------------|
| uuid | 13.0.0 | Generate unique IDs for image records and filenames | Already in use for all entity IDs. |
| @fastify/multipart | 9.3.0 | Future file upload support (already registered in workspace-transfer) | Phase 2. Already a dependency. |

### No New Dependencies Required

All libraries needed for Phase 1 are already project dependencies. Sharp needs to be added to `itemize-graphql/package.json` (currently only in POC).

**Installation:**
```bash
cd itemize-graphql && pnpm add sharp
```

**Version verification:**
- sharp: 0.34.5 (latest stable, verified via `npm view sharp version`)
- drizzle-orm: 0.44.6 (already in package.json)
- fastify: 5.6.1 (already in package.json)

## Architecture Patterns

### Recommended Project Structure
```
itemize-graphql/src/
├── db/schema.ts                    # ADD: entityImages table definition
├── repo/entity-images.ts           # NEW: CRUD operations for entity_images
├── loaders/entity-images.ts        # NEW: DataLoader for batching image queries
├── loaders/index.ts                # MODIFY: Register new loader
├── graphql/schema.ts               # MODIFY: Add EntityImage type + images field
├── graphql/resolvers.ts            # MODIFY: Add image field resolvers
├── routes/images.ts                # NEW: Auth-gated image serving route
├── services/image-storage/         # NEW: Storage abstraction layer
│   ├── types.ts                    #   StorageProvider interface
│   ├── local-provider.ts           #   Local filesystem implementation
│   └── index.ts                    #   Factory/initialization
├── services/image-processing.ts    # NEW: Sharp variant generation
├── env.ts                          # MODIFY: Add IMAGE_STORAGE_PATH
└── index.ts                        # MODIFY: Register image routes

itemize-web/src/
├── data/
│   ├── types/item.ts               # MODIFY: Add images to ItemDetailData
│   ├── fragments/item.ts           # MODIFY: Add images to ITEM_DETAIL_FIELDS
│   └── transformers/item.ts        # MODIFY: Transform image data
├── components/shared/entity/
│   └── entity-metadata-card.tsx    # MODIFY: Add image display above metadata
├── lib/query-keys.ts              # MODIFY: Add entityImageKeys
└── hooks/images/                  # NEW: (if needed, may inline into item queries)
```

### Pattern 1: Database Schema (Drizzle pgTable)
**What:** New `entityImages` table following existing polymorphic pattern from `tagInstances` and `recentViews`.
**When to use:** For the entity_images table definition.
**Example:**
```typescript
// Source: Matches existing tagInstances pattern in src/db/schema.ts
export const entityImages = pgTable(
  'entity_images',
  {
    id: text('id').primaryKey(),
    entityType: text('entity_type', { enum: ['item', 'category', 'location'] }).notNull(),
    entityId: text('entity_id').notNull(),
    workspaceId: text('workspace_id')
      .notNull()
      .references(() => workspaces.id),
    filename: text('filename').notNull(),       // Original filename for reference
    storageKey: text('storage_key').notNull(),   // Key in storage provider (path/uuid)
    mimeType: text('mime_type').notNull(),        // e.g., 'image/webp'
    sizeBytes: integer('size_bytes'),
    width: integer('width'),
    height: integer('height'),
    isPrimary: boolean('is_primary').notNull().default(false),
    provenance: text('provenance', {
      enum: ['user_upload', 'ai_extraction', 'system_generated'],
    }).notNull().default('user_upload'),
    sortOrder: integer('sort_order').notNull().default(0),
    createdAt: timestamp('created_at', { mode: 'date', withTimezone: true })
      .notNull()
      .default(sql`now()`),
    createdById: text('created_by_id')
      .notNull()
      .references(() => users.id),
    deleted: boolean('deleted').notNull().default(false),
    deletedAt: timestamp('deleted_at', { mode: 'date', withTimezone: true }),
  },
  (table) => ({
    entityIdx: index('entity_images_entity_type_entity_id_idx').on(
      table.entityType,
      table.entityId
    ),
    workspaceIdx: index('entity_images_workspace_id_idx').on(table.workspaceId),
    storageKeyIdx: uniqueIndex('entity_images_storage_key_unique').on(table.storageKey),
  })
);
```

### Pattern 2: Storage Abstraction Layer
**What:** Interface-based storage with local filesystem implementation, ready for S3 swap.
**When to use:** For all file read/write operations — never access filesystem directly from repo/routes.
**Example:**
```typescript
// src/services/image-storage/types.ts
export interface StorageProvider {
  store(key: string, data: Buffer, contentType: string): Promise<void>;
  retrieve(key: string): Promise<{ data: Buffer; contentType: string }>;
  delete(key: string): Promise<void>;
  exists(key: string): Promise<boolean>;
}

export interface ImageVariant {
  variant: 'original' | 'display' | 'thumbnail';
  buffer: Buffer;
  width: number;
  height: number;
  mimeType: string;
}

// src/services/image-storage/local-provider.ts
export class LocalStorageProvider implements StorageProvider {
  constructor(private basePath: string) {}

  async store(key: string, data: Buffer, _contentType: string): Promise<void> {
    const filePath = path.join(this.basePath, key);
    await fs.mkdir(path.dirname(filePath), { recursive: true });
    await fs.writeFile(filePath, data);
  }

  async retrieve(key: string): Promise<{ data: Buffer; contentType: string }> {
    const filePath = path.join(this.basePath, key);
    const data = await fs.readFile(filePath);
    const contentType = this.inferContentType(key);
    return { data, contentType };
  }
  // ...
}
```

### Pattern 3: Storage Key Structure
**What:** Hierarchical file organization by workspace and entity.
**When to use:** For generating storage keys when saving images.
**Example:**
```typescript
// Storage key format: {workspaceId}/{entityType}/{entityId}/{imageId}-{variant}.webp
// Examples:
//   ws_abc123/item/item_def456/img_ghi789-original.webp
//   ws_abc123/item/item_def456/img_ghi789-display.webp
//   ws_abc123/item/item_def456/img_ghi789-thumbnail.webp
function buildStorageKey(
  workspaceId: string,
  entityType: string,
  entityId: string,
  imageId: string,
  variant: string,
  extension: string
): string {
  return `${workspaceId}/${entityType}/${entityId}/${imageId}-${variant}.${extension}`;
}
```

### Pattern 4: Repository Pattern (Matching Existing)
**What:** Data access functions in `src/repo/entity-images.ts`.
**When to use:** For all database operations on entity_images.
**Example:**
```typescript
// Source: Follows existing pattern from src/repo/items.ts
export async function findImagesByEntityId(
  entityType: string,
  entityId: string
): Promise<EntityImage[]> {
  const db = await getDb();
  const result = await db
    .select()
    .from(entityImages)
    .where(
      and(
        eq(entityImages.entityType, entityType),
        eq(entityImages.entityId, entityId),
        eq(entityImages.deleted, false)
      )
    )
    .orderBy(entityImages.sortOrder);
  return normalizeTimestampsArray(result);
}

export async function findPrimaryImageByEntityId(
  entityType: string,
  entityId: string
): Promise<EntityImage | undefined> {
  const db = await getDb();
  const result = await db
    .select()
    .from(entityImages)
    .where(
      and(
        eq(entityImages.entityType, entityType),
        eq(entityImages.entityId, entityId),
        eq(entityImages.isPrimary, true),
        eq(entityImages.deleted, false)
      )
    )
    .limit(1);
  return result[0] ? normalizeTimestamps(result[0]) : undefined;
}
```

### Pattern 5: DataLoader Batch Loading (Matching Existing)
**What:** Batch load images for multiple entities in a single query.
**When to use:** For the GraphQL `images` field resolver on Item type.
**Example:**
```typescript
// Source: Follows existing pattern from src/loaders/items.ts
export async function batchLoadImagesByEntityKey(
  keys: readonly string[]
): Promise<EntityImage[][]> {
  const db = await getDb();
  
  // Keys are formatted as "entityType:entityId"
  const parsed = keys.map(k => {
    const [entityType, entityId] = k.split(':');
    return { entityType, entityId };
  });

  // Fetch all images for these entities in a single query
  const allImages = await db
    .select()
    .from(entityImages)
    .where(
      and(
        eq(entityImages.deleted, false),
        // Use OR conditions for each entity
        or(
          ...parsed.map(p =>
            and(
              eq(entityImages.entityType, p.entityType),
              eq(entityImages.entityId, p.entityId)
            )
          )
        )
      )
    )
    .orderBy(entityImages.sortOrder);

  // Group by composite key
  const grouped = new Map<string, EntityImage[]>();
  allImages.forEach(img => {
    const key = `${img.entityType}:${img.entityId}`;
    const existing = grouped.get(key) || [];
    existing.push(img);
    grouped.set(key, existing);
  });

  return keys.map(key => grouped.get(key as string) || []);
}
```

### Pattern 6: Auth-Gated Fastify Route (Matching Existing)
**What:** REST endpoint for serving image files with session cookie auth.
**When to use:** For the `/api/images/:id/:variant` route.
**Example:**
```typescript
// Source: Follows pattern from src/routes/workspace-transfer.ts
export async function imageRoutes(fastify: FastifyInstance) {
  fastify.get<{
    Params: { id: string; variant: string };
  }>('/api/images/:id/:variant', async (request, reply) => {
    // Authenticate via session cookie (same as workspace-transfer)
    const session = await auth.api.getSession({ headers: request.headers });
    if (!session?.user) {
      return reply.status(401).send({ error: 'Unauthorized' });
    }

    const { id, variant } = request.params;
    
    // Look up image record
    const image = await findImageById(id);
    if (!image) {
      return reply.status(404).send({ error: 'Image not found' });
    }

    // Verify workspace access
    const membership = await findWorkspaceMemberByWorkspaceAndUser(
      image.workspaceId,
      session.user.id
    );
    if (!membership) {
      return reply.status(403).send({ error: 'Forbidden' });
    }

    // Build storage key for requested variant
    const storageKey = buildVariantStorageKey(image.storageKey, variant);
    const { data, contentType } = await storage.retrieve(storageKey);

    reply.header('Content-Type', contentType);
    reply.header('Cache-Control', 'private, max-age=31536000, immutable');
    return reply.send(data);
  });
}
```

### Pattern 7: GraphQL Schema Extension
**What:** Add EntityImage type and images field to Item type.
**When to use:** For exposing images via GraphQL.
**Example:**
```graphql
type EntityImage {
  id: ID!
  entityType: NodeType!
  entityId: ID!
  isPrimary: Boolean!
  provenance: ImageProvenance!
  sortOrder: Int!
  thumbnailUrl: String!
  displayUrl: String!
  originalUrl: String!
  width: Int
  height: Int
  createdAt: String!
}

enum ImageProvenance {
  user_upload
  ai_extraction
  system_generated
}

# Extend Item type
type Item {
  # ... existing fields ...
  images: [EntityImage!]!
  primaryImage: EntityImage
}
```

### Pattern 8: Frontend Image Display
**What:** Image display in the EntityMetadataCard component.
**When to use:** For showing the primary image on item detail page.
**Example:**
```tsx
// Added at top of EntityMetadataCard, before metadata fields
// Per D-03: Only renders when item has images (no placeholder)
{primaryImage && (
  <div className="w-full overflow-hidden rounded-lg">
    <img
      src={primaryImage.displayUrl}
      alt={entity.name}
      className="w-full h-auto object-contain"
      loading="lazy"
    />
  </div>
)}
```

### Anti-Patterns to Avoid
- **Don't store image binary data in PostgreSQL:** Use filesystem/object storage for binary data, database for metadata only. BLOBs degrade DB performance.
- **Don't serve images through GraphQL:** Binary data doesn't belong in GraphQL responses. Use REST routes for file serving, GraphQL for metadata/URLs.
- **Don't generate variants synchronously on request:** Generate all variants at store time. Serving is just file retrieval.
- **Don't skip workspace access checks on image routes:** Images inherit workspace scoping. Every image access must verify membership.
- **Don't use entity_id as a foreign key reference:** The polymorphic pattern (entity_type + entity_id) can't have a formal FK. Use application-level integrity checks instead — this is the same approach used by `tagInstances` and `recentViews`.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Image resizing/format conversion | Custom ffmpeg/ImageMagick wrapper | sharp | Already validated in POC. Handles EXIF rotation, format conversion, resize in a single pipeline call. |
| Session authentication on routes | Custom cookie parsing | `auth.api.getSession({ headers: request.headers })` | Already used in workspace-transfer routes. Handles all session validation. |
| N+1 query prevention | Manual query batching | DataLoader (existing pattern) | Project already uses DataLoader for every nested field. Maintain consistency. |
| UUID generation | Custom ID generation | `uuid` package (v13, already a dependency) | Used for all entity IDs in the project. |
| MIME type detection | Custom extension mapping | sharp's format detection + simple extension map | Sharp already tells you the format on output. |
| Cache invalidation | Ad-hoc `queryClient.invalidateQueries` calls | `invalidationRegistry` (existing pattern) | Project has a centralized invalidation registry. Add image mutations there. |

**Key insight:** This project has extremely well-established patterns. The biggest risk is NOT following them (creating inconsistency) rather than the patterns being wrong.

## Common Pitfalls

### Pitfall 1: EXIF Orientation Not Handled
**What goes wrong:** Images appear rotated 90° or mirrored after processing.
**Why it happens:** Phone cameras store orientation in EXIF metadata. If you resize without rotating first, the image renders wrong.
**How to avoid:** Always call `.rotate()` before any other Sharp operations (as the POC already does). Sharp auto-reads EXIF orientation when `.rotate()` is called with no arguments.
**Warning signs:** Portrait photos appearing landscape in the UI.

### Pitfall 2: Storage Key Collision
**What goes wrong:** Two images overwrite each other on disk.
**Why it happens:** Using entity IDs alone (without unique image IDs) as storage paths, or reusing IDs across variants.
**How to avoid:** Include a unique image UUID AND the variant name in every storage key: `{workspace}/{entity_type}/{entity_id}/{image_uuid}-{variant}.webp`
**Warning signs:** Images showing wrong content for an item.

### Pitfall 3: Missing Workspace Access Check on Image Route
**What goes wrong:** Users can access images from workspaces they don't belong to by guessing image IDs.
**Why it happens:** Only checking authentication but not authorization (workspace membership).
**How to avoid:** After session validation, always check workspace membership via `findWorkspaceMemberByWorkspaceAndUser`. The image record stores `workspaceId` for this purpose.
**Warning signs:** None (security vulnerability — must be tested explicitly).

### Pitfall 4: Blocking Event Loop During Image Processing
**What goes wrong:** Server becomes unresponsive while processing large images.
**Why it happens:** Sharp is fast but processing a 20MB DSLR photo still takes time. Doing it synchronously in a request handler blocks all other requests.
**How to avoid:** For Phase 1 (programmatic image creation, not user upload), this is low risk. For Phase 2 (user uploads), consider processing in a background job. Sharp uses a thread pool internally so individual operations don't block the event loop, but starting many concurrent operations can exhaust the pool.
**Warning signs:** High event loop delay reported by `@fastify/under-pressure`.

### Pitfall 5: Not Registering New Route Before Mercurius
**What goes wrong:** Route doesn't work, or Mercurius swallows the `/api/images/*` path.
**Why it happens:** Fastify processes routes in registration order. The existing code registers routes before Mercurius.
**How to avoid:** Register `imageRoutes` in `src/index.ts` alongside other route registrations (health, metrics, workspace-transfer), before the Mercurius registration.
**Warning signs:** 404 on `/api/images/*` paths.

### Pitfall 6: Missing Primary Image Constraint Enforcement
**What goes wrong:** Multiple images marked as primary for the same entity, or no primary image when images exist.
**Why it happens:** No database-level enforcement of "exactly one primary per entity."
**How to avoid:** Enforce in application logic: when setting `isPrimary: true`, first set all other images for that entity to `isPrimary: false` in a transaction. When the first image is added to an entity, automatically mark it as primary.
**Warning signs:** Inconsistent primary image display.

### Pitfall 7: Large Image Files Exhaust Memory
**What goes wrong:** OOM errors when processing very large images.
**Why it happens:** Sharp's `toBuffer()` loads the entire processed image into memory. A 50MP camera produces ~150MB raw data.
**How to avoid:** Use Sharp's streaming API or `toFile()` when possible. For the storage layer, use streams instead of full buffers for large files. Set reasonable size limits (even before Phase 2 upload validation).
**Warning signs:** Process memory spikes during image processing.

## Code Examples

### Image Processing Service (Sharp Variant Generation)
```typescript
// src/services/image-processing.ts
import sharp from 'sharp';

const VARIANT_CONFIG = {
  thumbnail: { maxDimension: 200, quality: 80 },
  display: { maxDimension: 800, quality: 85 },
} as const;

export interface ProcessedVariant {
  variant: 'original' | 'thumbnail' | 'display';
  buffer: Buffer;
  width: number;
  height: number;
  mimeType: string;
  sizeBytes: number;
}

export async function processImageVariants(
  inputBuffer: Buffer
): Promise<ProcessedVariant[]> {
  const variants: ProcessedVariant[] = [];

  // Always store original (convert to WebP for consistency)
  const originalMeta = await sharp(inputBuffer).rotate().metadata();
  const originalWebp = await sharp(inputBuffer)
    .rotate()
    .webp({ quality: 90 })
    .toBuffer({ resolveWithObject: true });

  variants.push({
    variant: 'original',
    buffer: originalWebp.data,
    width: originalWebp.info.width,
    height: originalWebp.info.height,
    mimeType: 'image/webp',
    sizeBytes: originalWebp.data.length,
  });

  // Generate thumbnail and display variants
  for (const [name, config] of Object.entries(VARIANT_CONFIG)) {
    const result = await sharp(inputBuffer)
      .rotate()
      .resize(config.maxDimension, config.maxDimension, {
        fit: 'inside',
        withoutEnlargement: true,
      })
      .webp({ quality: config.quality })
      .toBuffer({ resolveWithObject: true });

    variants.push({
      variant: name as 'thumbnail' | 'display',
      buffer: result.data,
      width: result.info.width,
      height: result.info.height,
      mimeType: 'image/webp',
      sizeBytes: result.data.length,
    });
  }

  return variants;
}
```

### Seed/Test Image Creation
```typescript
// For Phase 1 testing without upload UI — create images programmatically
import { v4 as uuid } from 'uuid';

export async function storeEntityImage(
  inputBuffer: Buffer,
  entityType: 'item' | 'category' | 'location',
  entityId: string,
  workspaceId: string,
  createdById: string,
  provenance: 'user_upload' | 'ai_extraction' | 'system_generated' = 'user_upload'
): Promise<EntityImage> {
  const imageId = uuid();
  const variants = await processImageVariants(inputBuffer);

  // Store all variants
  for (const variant of variants) {
    const key = buildStorageKey(workspaceId, entityType, entityId, imageId, variant.variant, 'webp');
    await storage.store(key, variant.buffer, variant.mimeType);
  }

  // Get original variant metadata
  const original = variants.find(v => v.variant === 'original')!;

  // Determine if this should be primary (first image for entity)
  const existingImages = await findImagesByEntityId(entityType, entityId);
  const isPrimary = existingImages.length === 0;

  // Create database record
  const storageKey = buildStorageKey(workspaceId, entityType, entityId, imageId, 'original', 'webp');
  return createEntityImage({
    id: imageId,
    entityType,
    entityId,
    workspaceId,
    filename: `${imageId}.webp`,
    storageKey: `${workspaceId}/${entityType}/${entityId}/${imageId}`,
    mimeType: 'image/webp',
    sizeBytes: original.sizeBytes,
    width: original.width,
    height: original.height,
    isPrimary,
    provenance,
    sortOrder: existingImages.length,
    createdById,
  });
}
```

### GraphQL Resolver Pattern
```typescript
// In resolvers.ts Item type resolvers
Item: {
  // ... existing resolvers ...
  images: async (item: any, _args: any, context: any) => {
    const images = await context.loaders.imagesByEntity.load(`item:${item.id}`);
    return images.map((img: any) => ({
      ...img,
      thumbnailUrl: `/api/images/${img.id}/thumbnail`,
      displayUrl: `/api/images/${img.id}/display`,
      originalUrl: `/api/images/${img.id}/original`,
    }));
  },
  primaryImage: async (item: any, _args: any, context: any) => {
    const images = await context.loaders.imagesByEntity.load(`item:${item.id}`);
    const primary = images.find((img: any) => img.isPrimary);
    if (!primary) return null;
    return {
      ...primary,
      thumbnailUrl: `/api/images/${primary.id}/thumbnail`,
      displayUrl: `/api/images/${primary.id}/display`,
      originalUrl: `/api/images/${primary.id}/original`,
    };
  },
},
```

## Discretionary Decisions (Researcher Recommendations)

### Output Format: WebP
**Recommendation:** Use WebP for all generated variants (thumbnail, display, and original conversion).
**Rationale:**
- ~30% smaller than JPEG at equivalent quality (verified from sharp docs and Google's WebP comparison data)
- Supports transparency (unlike JPEG) — future-proofing for extracted items with transparent backgrounds
- Universal browser support since 2020 (all modern browsers including Safari 14+)
- Sharp has native WebP support — zero additional dependencies
- Single format simplifies content-type logic

### Exact Dimensions
**Recommendation:**
- Thumbnail: 200×200 max dimension (fit inside, preserve aspect ratio)
- Display: 800×800 max dimension (fit inside, preserve aspect ratio)
**Rationale:** These match the context decisions (D-12). 200px thumbnails are good for list views when Phase 4+ adds them. 800px display images are sharp on retina displays while keeping file sizes reasonable (~50-150KB for WebP).

### File Path Structure: Workspace/Entity Hierarchy
**Recommendation:** `{workspaceId}/{entityType}/{entityId}/{imageId}-{variant}.webp`
**Rationale:**
- Groups related files for easy cleanup when deleting entities
- Mirrors the workspace → entity ownership model
- Avoids flat directory with thousands of files (filesystem performance)
- Maps naturally to S3 prefixes when migrating later

### Migration Strategy: New Table
**Recommendation:** Create a new `entity_images` table via Drizzle migration. Do NOT alter existing entity tables.
**Rationale:**
- Existing entities (items, categories, locations) already have `asset`/`assetType` for icons/emojis
- Images are a separate concern with their own lifecycle
- Polymorphic pattern matches existing `tagInstances` and `recentViews`
- Clean migration: `pnpm db:generate` → `pnpm db:migrate`

### Error Handling for Corrupt Images
**Recommendation:** Wrap sharp operations in try/catch, log the error, and skip variant generation. Return a 404 or fallback for corrupt images on serving.
**Rationale:** Sharp throws clear errors for corrupt/unreadable images. Graceful degradation is better than crashing the entire operation.

### Loading State
**Recommendation:** Use a simple skeleton placeholder (matching existing `EntityDetailSkeleton` pattern) with the image's aspect ratio if known. CSS `aspect-ratio` from width/height stored in DB.
**Rationale:** Prevents layout shift. Consistent with existing loading patterns. Per D-03, only shown when image is expected (not as empty state).

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| JPEG for thumbnails | WebP for all variants | ~2020 (Safari 14 support) | 30% smaller files, universal support |
| ImageMagick/GraphicsMagick | Sharp (libvips) | ~2017 | 4-8x faster, less memory |
| Direct filesystem URLs | Auth-gated routes / presigned URLs | Standard practice | Security, access control |
| Storing variants as separate DB rows | One DB row per logical image, variants by convention | Common pattern | Simpler schema, fewer joins |

**Deprecated/outdated:**
- `gm` (GraphicsMagick wrapper): Abandoned in favor of Sharp. No reason to use it.
- `jimp`: Pure JS image processing — 10x slower than Sharp. Only useful when native modules aren't available.

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | Vitest 3.2.4 |
| Config file | `itemize-graphql/vitest.config.ts` |
| Quick run command | `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts` |
| Full suite command | `cd itemize-graphql && pnpm vitest run` |

### Phase Requirements → Test Map
| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| IMGS-01 | Store cropped thumbnails for items | unit | `cd itemize-graphql && pnpm vitest run tests/unit/services/image-processing.test.ts` | ❌ Wave 0 |
| IMGS-02 | Images display in item detail views | manual-only | Visual verification in browser | N/A — UI test |
| IMGS-03 | Images served via auth-gated routes | integration | `cd itemize-graphql && pnpm vitest run tests/integration/routes/images.test.ts` | ❌ Wave 0 |
| IMGS-04 | Schema supports items, categories, locations | unit | `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts` | ❌ Wave 0 |

### Sampling Rate
- **Per task commit:** `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts tests/unit/services/image-processing.test.ts -x`
- **Per wave merge:** `cd itemize-graphql && pnpm vitest run`
- **Phase gate:** Full suite green before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `tests/unit/services/image-processing.test.ts` — covers IMGS-01 (variant generation with Sharp)
- [ ] `tests/unit/repo/entity-images.test.ts` — covers IMGS-04 (CRUD operations, polymorphic queries)
- [ ] `tests/integration/routes/images.test.ts` — covers IMGS-03 (auth-gated serving, workspace access)

## Open Questions

1. **Nginx WebP MIME type**
   - What we know: The dev nginx config has a limited `types {}` block that doesn't include `image/webp`.
   - What's unclear: Whether Fastify sends its own Content-Type header (it does — the route sets it explicitly), making nginx's types block irrelevant for proxied responses.
   - Recommendation: Fastify sets Content-Type on the response, nginx proxies it through. Low risk — verify during integration testing. If needed, add `image/webp webp;` to nginx types block.

2. **Test image fixtures**
   - What we know: Phase 1 has no upload UI — images are created programmatically. Tests need sample image buffers.
   - What's unclear: Best approach for test fixtures.
   - Recommendation: Include a small (<10KB) test JPEG in `tests/fixtures/test-image.jpg` and load it in tests. Sharp can also generate test images programmatically: `sharp({ create: { width: 100, height: 100, channels: 3, background: '#ff0000' } })`.

## Sources

### Primary (HIGH confidence)
- **Codebase analysis** — Direct examination of all referenced files in itemize-graphql and itemize-web
- **POC validation** — `scripts/image-poc/src/crop.ts` confirms Sharp patterns
- **sharp 0.34.5** — Verified via `npm view sharp version` (latest stable)

### Secondary (MEDIUM confidence)
- **WebP browser support** — Based on Can I Use data (>97% global support as of 2024)
- **Sharp vs alternatives performance** — Based on Sharp's own benchmarks and widespread community consensus

### Tertiary (LOW confidence)
- None — all findings verified against codebase or official sources.

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH — All libraries already in use or validated in POC. Sharp version confirmed.
- Architecture: HIGH — Every pattern directly mirrors existing codebase patterns (repo, loader, resolver, route, hook, component).
- Pitfalls: HIGH — EXIF rotation confirmed in POC code. Security patterns confirmed from workspace-transfer route. Storage collision prevention is standard practice.
- Image format (WebP): HIGH — Sharp supports it natively, browser support is universal.

**Research date:** 2025-07-13
**Valid until:** 2025-08-13 (stable — all libraries are mature, no fast-moving concerns)
