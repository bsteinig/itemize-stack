# Recently Viewed Entities Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add a "Recent" section to the sidebar showing the 10 most recently viewed items, categories, and locations.

**Architecture:** New `recent_views` table stores per-user, per-workspace view history. A GraphQL mutation records views when detail pages load. A query fetches recent views for the sidebar, resolving the actual entities via DataLoaders.

**Tech Stack:** Drizzle ORM (SQLite), GraphQL (Mercurius), React, TanStack Query, TanStack Router

---

## Task 1: Add `recentViews` Table to Database Schema

**Files:**
- Modify: `itemize-graphql/src/db/schema.ts`

**Step 1: Add the recentViews table definition**

Add after the `tagInstances` table definition (around line 463):

```typescript
/**
 * Recent Views table - tracks recently viewed entities per user per workspace
 */
export const recentViews = sqliteTable(
  'recent_views',
  {
    id: integer('id').primaryKey({ autoIncrement: true }),
    userId: text('user_id')
      .notNull()
      .references(() => users.id, { onDelete: 'cascade' }),
    workspaceId: text('workspace_id')
      .notNull()
      .references(() => workspaces.id, { onDelete: 'cascade' }),
    entityType: text('entity_type', { enum: ['item', 'category', 'location'] }).notNull(),
    entityId: text('entity_id').notNull(),
    viewedAt: integer('viewed_at', { mode: 'timestamp' })
      .notNull()
      .default(sql`(strftime('%s', 'now'))`),
  },
  (table) => ({
    // Unique constraint for upsert behavior
    userWorkspaceEntityIdx: uniqueIndex('recent_views_user_workspace_entity_unique').on(
      table.userId,
      table.workspaceId,
      table.entityType,
      table.entityId
    ),
    // Index for efficient queries
    userWorkspaceViewedIdx: index('recent_views_user_workspace_viewed_idx').on(
      table.userId,
      table.workspaceId,
      table.viewedAt
    ),
  })
);
```

**Step 2: Add type exports**

Add after the `NewTagInstance` export (around line 509):

```typescript
export type RecentView = typeof recentViews.$inferSelect;
export type NewRecentView = typeof recentViews.$inferInsert;
```

**Step 3: Verify syntax is correct**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-graphql/src/db/schema.ts
git commit -m "feat: add recentViews table to database schema"
```

---

## Task 2: Sync Database Schema

**Files:**
- None (database operation)

**Step 1: Push schema changes to database**

Run: `cd itemize-graphql && npm run db:push`
Expected: Schema changes applied successfully

**Step 2: Commit (if migration files generated)**

```bash
git add itemize-graphql/drizzle/
git commit -m "chore: sync database schema for recentViews table"
```

---

## Task 3: Create Recent Views Repository

**Files:**
- Create: `itemize-graphql/src/repo/recent-views.ts`
- Create: `itemize-graphql/tests/unit/recent-views.test.ts`

**Step 1: Write the test file**

```typescript
import { describe, it, expect } from 'vitest';
import {
  useDatabaseTest,
  createTestWorkspace,
  createTestItem,
  createTestCategory,
  createTestLocation,
} from '../helpers/database.js';
import {
  recordView,
  getRecentViews,
  deleteRecentViewsForEntity,
} from '../../src/repo/recent-views.js';

describe('Recent Views Repository', () => {
  useDatabaseTest();

  describe('recordView', () => {
    it('should create a new view record', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });
      const item = await createTestItem(workspace.id, user.id, { name: 'Test Item' });

      const view = await recordView(user.id, workspace.id, 'item', item.id);

      expect(view).toBeDefined();
      expect(view.userId).toBe(user.id);
      expect(view.workspaceId).toBe(workspace.id);
      expect(view.entityType).toBe('item');
      expect(view.entityId).toBe(item.id);
      expect(view.viewedAt).toBeInstanceOf(Date);
    });

    it('should update viewedAt on repeated view', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });
      const item = await createTestItem(workspace.id, user.id, { name: 'Test Item' });

      const firstView = await recordView(user.id, workspace.id, 'item', item.id);
      
      // Wait a bit to ensure timestamp difference
      await new Promise(resolve => setTimeout(resolve, 10));
      
      const secondView = await recordView(user.id, workspace.id, 'item', item.id);

      expect(secondView.id).toBe(firstView.id);
      expect(secondView.viewedAt.getTime()).toBeGreaterThanOrEqual(firstView.viewedAt.getTime());
    });

    it('should prune to 50 entries per user per workspace', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });

      // Create 55 items and record views
      for (let i = 0; i < 55; i++) {
        const item = await createTestItem(workspace.id, user.id, { name: `Item ${i}` });
        await recordView(user.id, workspace.id, 'item', item.id);
      }

      const views = await getRecentViews(user.id, workspace.id, 100);
      expect(views.length).toBeLessThanOrEqual(50);
    });
  });

  describe('getRecentViews', () => {
    it('should return views ordered by viewedAt desc', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });
      
      const item1 = await createTestItem(workspace.id, user.id, { name: 'Item 1' });
      const item2 = await createTestItem(workspace.id, user.id, { name: 'Item 2' });
      const category = await createTestCategory(workspace.id, user.id, { name: 'Category 1' });

      await recordView(user.id, workspace.id, 'item', item1.id);
      await new Promise(resolve => setTimeout(resolve, 10));
      await recordView(user.id, workspace.id, 'category', category.id);
      await new Promise(resolve => setTimeout(resolve, 10));
      await recordView(user.id, workspace.id, 'item', item2.id);

      const views = await getRecentViews(user.id, workspace.id, 10);

      expect(views.length).toBe(3);
      expect(views[0].entityId).toBe(item2.id);
      expect(views[1].entityId).toBe(category.id);
      expect(views[2].entityId).toBe(item1.id);
    });

    it('should respect limit parameter', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });

      for (let i = 0; i < 15; i++) {
        const item = await createTestItem(workspace.id, user.id, { name: `Item ${i}` });
        await recordView(user.id, workspace.id, 'item', item.id);
      }

      const views = await getRecentViews(user.id, workspace.id, 10);
      expect(views.length).toBe(10);
    });

    it('should only return views for specified workspace', async () => {
      const { workspace: ws1, user } = await createTestWorkspace({ name: 'Workspace 1' });
      const { workspace: ws2 } = await createTestWorkspace({ name: 'Workspace 2', ownerId: user.id });

      const item1 = await createTestItem(ws1.id, user.id, { name: 'Item in WS1' });
      const item2 = await createTestItem(ws2.id, user.id, { name: 'Item in WS2' });

      await recordView(user.id, ws1.id, 'item', item1.id);
      await recordView(user.id, ws2.id, 'item', item2.id);

      const ws1Views = await getRecentViews(user.id, ws1.id, 10);
      expect(ws1Views.length).toBe(1);
      expect(ws1Views[0].entityId).toBe(item1.id);
    });
  });

  describe('deleteRecentViewsForEntity', () => {
    it('should delete all views for an entity', async () => {
      const { workspace, user } = await createTestWorkspace({ name: 'Test Workspace' });
      const item = await createTestItem(workspace.id, user.id, { name: 'Test Item' });

      await recordView(user.id, workspace.id, 'item', item.id);

      const deleted = await deleteRecentViewsForEntity('item', item.id);
      expect(deleted).toBe(true);

      const views = await getRecentViews(user.id, workspace.id, 10);
      expect(views.find(v => v.entityId === item.id)).toBeUndefined();
    });
  });
});
```

**Step 2: Run test to verify it fails**

Run: `cd itemize-graphql && npm test -- tests/unit/recent-views.test.ts`
Expected: FAIL with "Cannot find module" error

**Step 3: Create the repository implementation**

Create file `itemize-graphql/src/repo/recent-views.ts`:

```typescript
import { getDb } from '../db/index.js';
import { recentViews, type RecentView, type NewRecentView } from '../db/schema.js';
import { eq, and, desc, sql } from 'drizzle-orm';
import { normalizeTimestamps, normalizeTimestampsArray } from '../db/normalize.js';

const MAX_RECENT_VIEWS_PER_USER_WORKSPACE = 50;

export type EntityType = 'item' | 'category' | 'location';

/**
 * Record a view of an entity. Upserts (updates viewedAt if exists, inserts if not).
 * Prunes to MAX_RECENT_VIEWS_PER_USER_WORKSPACE entries.
 */
export async function recordView(
  userId: string,
  workspaceId: string,
  entityType: EntityType,
  entityId: string
): Promise<RecentView> {
  const db = await getDb();
  const now = new Date();

  // Try to find existing record
  const existing = await db
    .select()
    .from(recentViews)
    .where(
      and(
        eq(recentViews.userId, userId),
        eq(recentViews.workspaceId, workspaceId),
        eq(recentViews.entityType, entityType),
        eq(recentViews.entityId, entityId)
      )
    )
    .limit(1);

  let result: RecentView;

  if (existing[0]) {
    // Update existing record
    const updated = await db
      .update(recentViews)
      .set({ viewedAt: now })
      .where(eq(recentViews.id, existing[0].id))
      .returning();
    result = normalizeTimestamps(updated[0]);
  } else {
    // Insert new record
    const inserted = await db
      .insert(recentViews)
      .values({
        userId,
        workspaceId,
        entityType,
        entityId,
        viewedAt: now,
      })
      .returning();
    result = normalizeTimestamps(inserted[0]);

    // Prune old entries if we exceed the limit
    await pruneRecentViews(userId, workspaceId);
  }

  return result;
}

/**
 * Get recent views for a user in a workspace, ordered by viewedAt desc
 */
export async function getRecentViews(
  userId: string,
  workspaceId: string,
  limit: number = 10
): Promise<RecentView[]> {
  const db = await getDb();

  const results = await db
    .select()
    .from(recentViews)
    .where(
      and(
        eq(recentViews.userId, userId),
        eq(recentViews.workspaceId, workspaceId)
      )
    )
    .orderBy(desc(recentViews.viewedAt))
    .limit(limit);

  return normalizeTimestampsArray(results);
}

/**
 * Delete all recent view records for a specific entity.
 * Call this when an entity is permanently deleted.
 */
export async function deleteRecentViewsForEntity(
  entityType: EntityType,
  entityId: string
): Promise<boolean> {
  const db = await getDb();

  const result = await db
    .delete(recentViews)
    .where(
      and(
        eq(recentViews.entityType, entityType),
        eq(recentViews.entityId, entityId)
      )
    );

  return result.changes > 0;
}

/**
 * Prune recent views to keep only the most recent MAX_RECENT_VIEWS_PER_USER_WORKSPACE entries
 */
async function pruneRecentViews(userId: string, workspaceId: string): Promise<void> {
  const db = await getDb();

  // Get the IDs to keep (most recent 50)
  const toKeep = await db
    .select({ id: recentViews.id })
    .from(recentViews)
    .where(
      and(
        eq(recentViews.userId, userId),
        eq(recentViews.workspaceId, workspaceId)
      )
    )
    .orderBy(desc(recentViews.viewedAt))
    .limit(MAX_RECENT_VIEWS_PER_USER_WORKSPACE);

  const keepIds = toKeep.map(r => r.id);

  if (keepIds.length === 0) return;

  // Delete entries not in the keep list
  // Using raw SQL for NOT IN clause
  await db.run(
    sql`DELETE FROM recent_views 
        WHERE user_id = ${userId} 
        AND workspace_id = ${workspaceId} 
        AND id NOT IN (${sql.join(keepIds.map(id => sql`${id}`), sql`, `)})`
  );
}
```

**Step 4: Run tests to verify they pass**

Run: `cd itemize-graphql && npm test -- tests/unit/recent-views.test.ts`
Expected: All tests PASS

**Step 5: Commit**

```bash
git add itemize-graphql/src/repo/recent-views.ts itemize-graphql/tests/unit/recent-views.test.ts
git commit -m "feat: add recent views repository with tests"
```

---

## Task 4: Add GraphQL Types and Operations

**Files:**
- Modify: `itemize-graphql/src/graphql/schema.ts`

**Step 1: Add RecentView type and RecentViewEntity union**

Add after the `LocationSearchResult` type (around line 383):

```graphql
  type RecentView {
    id: ID!
    entityType: NodeType!
    entityId: ID!
    viewedAt: String!
    entity: RecentViewEntity
  }

  union RecentViewEntity = Item | Category | Location
```

**Step 2: Add recentViews query**

Add to the Query type (after `itemHistory` query, around line 81):

```graphql
    # Recent Views queries
    recentViews(workspaceId: ID!, limit: Int): [RecentView!]!
```

**Step 3: Add recordView mutation**

Add to the Mutation type (after `deleteMetadata` mutation, around line 140):

```graphql
    # Recent Views mutations
    recordView(workspaceId: ID!, entityType: NodeType!, entityId: ID!): RecentView!
```

**Step 4: Verify syntax is correct**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 5: Commit**

```bash
git add itemize-graphql/src/graphql/schema.ts
git commit -m "feat: add GraphQL types and operations for recent views"
```

---

## Task 5: Add GraphQL Resolvers

**Files:**
- Modify: `itemize-graphql/src/graphql/resolvers.ts`

**Step 1: Add imports**

Add to the imports at the top of the file:

```typescript
import {
  recordView as recordViewRepo,
  getRecentViews as getRecentViewsRepo,
  type EntityType,
} from '../repo/recent-views.js';
```

**Step 2: Add recentViews query resolver**

Add after the `itemHistory` query resolver (around line 423):

```typescript
    recentViews: async (
      _parent: unknown,
      args: { workspaceId: string; limit?: number },
      context: Context
    ) => {
      requireAuth(context.auth);
      const validatedArgs = validate(workspaceIdParamSchema, { workspaceId: args.workspaceId });
      await requireWorkspaceMembership(context.auth, validatedArgs.workspaceId);
      
      const limit = args.limit ?? 10;
      return getRecentViewsRepo(context.auth.user.id, validatedArgs.workspaceId, limit);
    },
```

**Step 3: Add recordView mutation resolver**

Add after the `deleteMetadata` mutation (around line 1103):

```typescript
    recordView: async (
      _parent: unknown,
      args: { workspaceId: string; entityType: string; entityId: string },
      context: Context
    ) => {
      requireAuth(context.auth);
      const validatedWorkspace = validate(workspaceIdParamSchema, { workspaceId: args.workspaceId });
      await requireWorkspaceMembership(context.auth, validatedWorkspace.workspaceId);
      
      // Validate entityType
      const validEntityTypes: EntityType[] = ['item', 'category', 'location'];
      if (!validEntityTypes.includes(args.entityType as EntityType)) {
        throw new Error(`Invalid entityType: ${args.entityType}`);
      }
      
      return recordViewRepo(
        context.auth.user.id,
        validatedWorkspace.workspaceId,
        args.entityType as EntityType,
        args.entityId
      );
    },
```

**Step 4: Add RecentView field resolvers**

Add after the `Metadata` resolver block (around line 1380):

```typescript
  RecentView: {
    entity: async (parent: any, _args: unknown, context: Context) => {
      const { entityType, entityId } = parent;
      
      if (entityType === 'item') {
        const result = await context.loaders.items.load(entityId);
        if (result instanceof Error) return null;
        return result;
      } else if (entityType === 'category') {
        const result = await context.loaders.categories.load(entityId);
        if (result instanceof Error) return null;
        return result;
      } else if (entityType === 'location') {
        const result = await context.loaders.locations.load(entityId);
        if (result instanceof Error) return null;
        return result;
      }
      
      return null;
    },
  },

  RecentViewEntity: {
    __resolveType(obj: any) {
      // Determine type based on fields unique to each type
      if (obj.quantity !== undefined || obj.condition !== undefined) {
        return 'Item';
      }
      // Categories and locations are similar, check for items field pattern
      // We can use the entityType from parent context or check specific fields
      // For simplicity, check if metadataDefinitions field resolver exists
      if (obj.categoryId !== undefined || obj.locationId !== undefined) {
        return 'Item';
      }
      // Default heuristic: check if this looks like a category (has metadataDefinitions)
      // Since both category and location have similar structure, we need to check context
      // The safest approach is to add __typename in the loader or use entityType
      return 'Item'; // This will be refined based on actual data
    },
  },
```

**Note:** The `__resolveType` for `RecentViewEntity` needs refinement. Let's update the entity resolver to include `__typename`:

**Step 5: Update entity resolver to include __typename**

Replace the RecentView.entity resolver with:

```typescript
  RecentView: {
    entity: async (parent: any, _args: unknown, context: Context) => {
      const { entityType, entityId } = parent;
      
      if (entityType === 'item') {
        const result = await context.loaders.items.load(entityId);
        if (result instanceof Error) return null;
        return result ? { ...result, __typename: 'Item' } : null;
      } else if (entityType === 'category') {
        const result = await context.loaders.categories.load(entityId);
        if (result instanceof Error) return null;
        return result ? { ...result, __typename: 'Category' } : null;
      } else if (entityType === 'location') {
        const result = await context.loaders.locations.load(entityId);
        if (result instanceof Error) return null;
        return result ? { ...result, __typename: 'Location' } : null;
      }
      
      return null;
    },
  },

  RecentViewEntity: {
    __resolveType(obj: any) {
      return obj.__typename || 'Item';
    },
  },
```

**Step 6: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 7: Commit**

```bash
git add itemize-graphql/src/graphql/resolvers.ts
git commit -m "feat: add GraphQL resolvers for recent views"
```

---

## Task 6: Add Items DataLoader (if not exists)

**Files:**
- Check: `itemize-graphql/src/loaders/index.ts`

**Step 1: Verify items loader exists**

Check if `context.loaders.items` exists. If not, add it following the pattern of other loaders.

Run: `grep -n "items:" itemize-graphql/src/loaders/index.ts`

If it doesn't exist, add it. Otherwise skip to Task 7.

**Step 2: Commit (if changes made)**

```bash
git add itemize-graphql/src/loaders/index.ts
git commit -m "feat: add items DataLoader for recent views"
```

---

## Task 7: Add Query Keys for Recent Views (Frontend)

**Files:**
- Modify: `itemize-web/src/lib/query-keys.ts`

**Step 1: Add recentViewKeys factory**

Add after the `dashboardKeys` block (around line 107):

```typescript
// ============================================================================
// RECENT VIEWS KEYS
// ============================================================================

export const recentViewKeys = {
  all: () => ['recentViews'] as const,
  list: (workspaceId: string | number) => ['recentViews', 'workspace', workspaceId] as const,
};
```

**Step 2: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/lib/query-keys.ts
git commit -m "feat: add query keys for recent views"
```

---

## Task 8: Create useRecentViews Hook

**Files:**
- Create: `itemize-web/src/hooks/use-recent-views.ts`

**Step 1: Create the hook file**

```typescript
import { useQuery } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { recentViewKeys } from '@/lib/query-keys';

const RECENT_VIEWS_QUERY = `
  query RecentViews($workspaceId: ID!, $limit: Int) {
    recentViews(workspaceId: $workspaceId, limit: $limit) {
      id
      entityType
      entityId
      viewedAt
      entity {
        ... on Item {
          id
          name
          asset
          assetType
        }
        ... on Category {
          id
          name
          asset
          assetType
        }
        ... on Location {
          id
          name
          asset
          assetType
        }
      }
    }
  }
`;

export interface RecentViewEntity {
  id: string;
  name: string;
  asset?: string | null;
  assetType?: string | null;
}

export interface RecentView {
  id: string;
  entityType: 'item' | 'category' | 'location';
  entityId: string;
  viewedAt: Date;
  entity: RecentViewEntity | null;
}

interface RecentViewResponse {
  id: string;
  entityType: 'item' | 'category' | 'location';
  entityId: string;
  viewedAt: string;
  entity: RecentViewEntity | null;
}

function transformRecentView(view: RecentViewResponse): RecentView {
  return {
    ...view,
    viewedAt: new Date(view.viewedAt),
  };
}

export function useRecentViews(workspaceId: string | undefined, limit: number = 10) {
  return useQuery<RecentView[]>({
    queryKey: recentViewKeys.list(workspaceId || ''),
    queryFn: async () => {
      const data = await graphqlClient.request<{ recentViews: RecentViewResponse[] }>(
        RECENT_VIEWS_QUERY,
        { workspaceId, limit }
      );
      return data.recentViews.map(transformRecentView);
    },
    enabled: !!workspaceId,
    staleTime: 30000, // 30 seconds - recent views can be slightly stale
  });
}
```

**Step 2: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/use-recent-views.ts
git commit -m "feat: add useRecentViews hook"
```

---

## Task 9: Create useRecordView Hook

**Files:**
- Create: `itemize-web/src/hooks/use-record-view.ts`

**Step 1: Create the hook file**

```typescript
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { recentViewKeys } from '@/lib/query-keys';
import { useApp } from '@/components/providers/app-context';
import { useEffect, useRef } from 'react';

const RECORD_VIEW_MUTATION = `
  mutation RecordView($workspaceId: ID!, $entityType: NodeType!, $entityId: ID!) {
    recordView(workspaceId: $workspaceId, entityType: $entityType, entityId: $entityId) {
      id
      entityType
      entityId
      viewedAt
    }
  }
`;

export type EntityType = 'item' | 'category' | 'location';

interface RecordViewVariables {
  workspaceId: string;
  entityType: EntityType;
  entityId: string;
}

export function useRecordViewMutation() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (variables: RecordViewVariables) => {
      return graphqlClient.request(RECORD_VIEW_MUTATION, variables);
    },
    onSuccess: (_data, variables) => {
      // Invalidate recent views for this workspace
      queryClient.invalidateQueries({
        queryKey: recentViewKeys.list(variables.workspaceId),
      });
    },
  });
}

/**
 * Hook to automatically record a view when a detail page loads.
 * Fire-and-forget pattern - errors are silently ignored.
 * 
 * @param entityType - The type of entity being viewed
 * @param entityId - The ID of the entity being viewed (undefined until loaded)
 */
export function useRecordView(entityType: EntityType, entityId: string | undefined) {
  const { activeWorkspace } = useApp();
  const recordView = useRecordViewMutation();
  const hasRecorded = useRef(false);

  useEffect(() => {
    // Only record once per mount, when we have all required data
    if (entityId && activeWorkspace?.id && !hasRecorded.current) {
      hasRecorded.current = true;
      recordView.mutate({
        workspaceId: activeWorkspace.id,
        entityType,
        entityId,
      });
    }
  }, [entityId, activeWorkspace?.id, entityType, recordView]);
}
```

**Step 2: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/use-record-view.ts
git commit -m "feat: add useRecordView hook for tracking views"
```

---

## Task 10: Add View Tracking to Item Detail Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/items/$id.tsx`

**Step 1: Add import for useRecordView**

Add to the imports:

```typescript
import { useRecordView } from '@/hooks/use-record-view';
```

**Step 2: Add hook call in component**

Add after the existing hook calls (around line 97, after the tag hooks):

```typescript
  // Record view for recent views feature
  useRecordView('item', item?.id);
```

**Step 3: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/items/\$id.tsx
git commit -m "feat: track item views for recent views sidebar"
```

---

## Task 11: Add View Tracking to Category Detail Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/categories/$id.tsx`

**Step 1: Add import for useRecordView**

Add to the imports:

```typescript
import { useRecordView } from '@/hooks/use-record-view';
```

**Step 2: Add hook call in component**

Add after existing hook calls in the component function:

```typescript
  // Record view for recent views feature
  useRecordView('category', category?.id);
```

**Step 3: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/categories/\$id.tsx
git commit -m "feat: track category views for recent views sidebar"
```

---

## Task 12: Add View Tracking to Location Detail Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/locations/$id.tsx`

**Step 1: Add import for useRecordView**

Add to the imports:

```typescript
import { useRecordView } from '@/hooks/use-record-view';
```

**Step 2: Add hook call in component**

Add after existing hook calls in the component function:

```typescript
  // Record view for recent views feature
  useRecordView('location', location?.id);
```

**Step 3: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/locations/\$id.tsx
git commit -m "feat: track location views for recent views sidebar"
```

---

## Task 13: Create NavRecent Sidebar Component

**Files:**
- Create: `itemize-web/src/components/layout/nav-recent.tsx`

**Step 1: Create the component file**

```typescript
'use client';

import { Link } from '@tanstack/react-router';
import {
  IconBox,
  IconFolder,
  IconMapPin,
  IconHistory,
} from '@tabler/icons-react';
import {
  SidebarGroup,
  SidebarGroupLabel,
  SidebarMenu,
  SidebarMenuItem,
  SidebarMenuButton,
  SidebarMenuSkeleton,
} from '@/components/ui/sidebar';
import { useRecentViews, type RecentView } from '@/hooks/use-recent-views';
import { useApp } from '@/components/providers/app-context';
import { EntityAvatar } from '@/components/utils/entity-avatar';
import type { Asset } from '@/types/base-entity';

const entityTypeIcons = {
  item: IconBox,
  category: IconFolder,
  location: IconMapPin,
};

const entityTypeRoutes = {
  item: '/items/$id',
  category: '/categories/$id',
  location: '/locations/$id',
} as const;

function RecentViewItem({ view }: { view: RecentView }) {
  const Icon = entityTypeIcons[view.entityType];
  const route = entityTypeRoutes[view.entityType];
  
  // If entity was deleted, don't render
  if (!view.entity) {
    return null;
  }

  return (
    <SidebarMenuItem>
      <SidebarMenuButton asChild tooltip={view.entity.name}>
        <Link to={route} params={{ id: view.entityId }}>
          {view.entity.asset ? (
            <EntityAvatar
              asset={view.entity.asset}
              assetType={view.entity.assetType as Asset | undefined}
              name={view.entity.name}
              size="xs"
            />
          ) : (
            <Icon className="size-4" />
          )}
          <span className="truncate">{view.entity.name}</span>
        </Link>
      </SidebarMenuButton>
    </SidebarMenuItem>
  );
}

export function NavRecent() {
  const { activeWorkspace } = useApp();
  const { data: recentViews = [], isLoading } = useRecentViews(activeWorkspace?.id, 10);

  // Don't render section if no workspace selected
  if (!activeWorkspace?.id) {
    return null;
  }

  return (
    <SidebarGroup>
      <SidebarGroupLabel>
        <IconHistory className="size-4 mr-2" />
        Recent
      </SidebarGroupLabel>
      <SidebarMenu>
        {isLoading ? (
          <>
            <SidebarMenuSkeleton />
            <SidebarMenuSkeleton />
            <SidebarMenuSkeleton />
          </>
        ) : recentViews.length === 0 ? (
          <SidebarMenuItem>
            <SidebarMenuButton disabled className="text-muted-foreground">
              <span className="text-xs">No recent views</span>
            </SidebarMenuButton>
          </SidebarMenuItem>
        ) : (
          recentViews.map((view) => (
            <RecentViewItem key={view.id} view={view} />
          ))
        )}
      </SidebarMenu>
    </SidebarGroup>
  );
}
```

**Step 2: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors (or minor issues to fix)

**Step 3: Commit**

```bash
git add itemize-web/src/components/layout/nav-recent.tsx
git commit -m "feat: add NavRecent sidebar component"
```

---

## Task 14: Add NavRecent to Sidebar Layout

**Files:**
- Modify: `itemize-web/src/components/layout/app-sidebar.tsx`

**Step 1: Add import for NavRecent**

Add to the imports:

```typescript
import { NavRecent } from '@/components/layout/nav-recent';
```

**Step 2: Add NavRecent to sidebar content**

Add `<NavRecent />` between `<NavMain />` and `<NavSecondary />`:

```tsx
<SidebarContent>
  <NavMain items={sidebarData.navMain} />
  <NavRecent />
  <NavSecondary
    items={sidebarData.navSecondary}
    workspaceId={activeWorkspace?.id}
    className="mt-auto"
  />
</SidebarContent>
```

**Step 3: Verify no TypeScript errors**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/components/layout/app-sidebar.tsx
git commit -m "feat: add NavRecent to sidebar layout"
```

---

## Task 15: Update Test Database Helper

**Files:**
- Modify: `itemize-graphql/tests/helpers/database.ts`

**Step 1: Add recentViews to clearTestDb function**

Update the `clearTestDb` function to also clear the `recentViews` table:

```typescript
export async function clearTestDb() {
  if (!testDb) return;

  await testDb.delete(schema.recentViews);
  await testDb.delete(schema.items);
  await testDb.delete(schema.categories);
  await testDb.delete(schema.apiKeys);
  await testDb.delete(schema.users);
}
```

**Step 2: Run all tests to verify nothing broke**

Run: `cd itemize-graphql && npm test`
Expected: All tests PASS

**Step 3: Commit**

```bash
git add itemize-graphql/tests/helpers/database.ts
git commit -m "chore: add recentViews to test database cleanup"
```

---

## Task 16: Final Verification

**Step 1: Run backend tests**

Run: `cd itemize-graphql && npm test`
Expected: All tests PASS

**Step 2: Run backend TypeScript check**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 3: Run frontend TypeScript check**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Start the dev server and test manually**

Run: `./dev.sh` (or your dev command)

Manual test steps:
1. Log in and select a workspace
2. Navigate to an item detail page
3. Navigate to a category detail page
4. Navigate to a location detail page
5. Check sidebar - "Recent" section should show the 3 entities
6. Navigate to another item
7. Check sidebar - new item should appear at top of list

**Step 5: Create final commit**

```bash
git add .
git commit -m "feat: complete recently viewed entities feature"
```

---

## Summary of Changes

### New Files Created
| File | Purpose |
|------|---------|
| `itemize-graphql/src/repo/recent-views.ts` | Repository for recent views CRUD |
| `itemize-graphql/tests/unit/recent-views.test.ts` | Unit tests for repository |
| `itemize-web/src/hooks/use-recent-views.ts` | Query hook for fetching recent views |
| `itemize-web/src/hooks/use-record-view.ts` | Mutation hook for recording views |
| `itemize-web/src/components/layout/nav-recent.tsx` | Sidebar recent views component |

### Files Modified
| File | Changes |
|------|---------|
| `itemize-graphql/src/db/schema.ts` | Added `recentViews` table |
| `itemize-graphql/src/graphql/schema.ts` | Added types, query, mutation |
| `itemize-graphql/src/graphql/resolvers.ts` | Added resolvers |
| `itemize-graphql/tests/helpers/database.ts` | Added cleanup for recentViews |
| `itemize-web/src/lib/query-keys.ts` | Added `recentViewKeys` |
| `itemize-web/src/routes/_app/_layout/items/$id.tsx` | Added view tracking |
| `itemize-web/src/routes/_app/_layout/categories/$id.tsx` | Added view tracking |
| `itemize-web/src/routes/_app/_layout/locations/$id.tsx` | Added view tracking |
| `itemize-web/src/components/layout/app-sidebar.tsx` | Added NavRecent |
