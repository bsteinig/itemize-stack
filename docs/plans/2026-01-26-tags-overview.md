# Tags Overview & Detail Pages Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement `/tags` list page and `/tags/$id` detail page with full tag management capabilities.

**Architecture:** Extend Tag GraphQL type with per-entity counts and paginated entity connections. Use offset-based pagination matching existing `itemsPaginated` pattern. Frontend uses TanStack Query hooks for data fetching.

**Tech Stack:** Fastify/Mercurius GraphQL, Drizzle ORM, React, TanStack Router/Query, Radix Tabs

---

## Task 1: Add Repository Count Functions

**Files:**
- Modify: `itemize-graphql/src/repo/tags.ts`

**Step 1: Add count functions to tags.ts**

Add these functions after the existing `findTagInstancesByTagId` function (around line 68):

```typescript
/**
 * Count tagged entities by type
 */

export async function countItemsByTagId(tagId: string): Promise<number> {
  const db = await getDb();
  const result = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .where(and(eq(tagInstances.tagId, tagId), eq(tagInstances.nodeType, 'item')));
  return result[0]?.count ?? 0;
}

export async function countCategoriesByTagId(tagId: string): Promise<number> {
  const db = await getDb();
  const result = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .where(and(eq(tagInstances.tagId, tagId), eq(tagInstances.nodeType, 'category')));
  return result[0]?.count ?? 0;
}

export async function countLocationsByTagId(tagId: string): Promise<number> {
  const db = await getDb();
  const result = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .where(and(eq(tagInstances.tagId, tagId), eq(tagInstances.nodeType, 'location')));
  return result[0]?.count ?? 0;
}
```

**Step 2: Add sql import**

At the top of the file, update the drizzle-orm import:

```typescript
import { eq, and, inArray, sql } from 'drizzle-orm';
```

**Step 3: Verify build compiles**

Run: `pnpm build`
Expected: Build succeeds with no errors

**Step 4: Commit**

```bash
git add itemize-graphql/src/repo/tags.ts
git commit -m "feat(tags): add count functions for tagged entities by type"
```

---

## Task 2: Add Repository Paginated Find Functions

**Files:**
- Modify: `itemize-graphql/src/repo/tags.ts`

**Step 1: Add import for entity tables**

Update the schema import at the top:

```typescript
import {
  tags,
  tagInstances,
  items,
  categories,
  locations,
  type Tag,
  type NewTag,
  type TagInstance,
  type NewTagInstance,
  type Item,
  type Category,
  type Location,
} from '../db/schema.js';
```

**Step 2: Add paginated find functions**

Add after the count functions:

```typescript
/**
 * Paginated queries for tagged entities
 */

export interface PaginatedResult<T> {
  data: T[];
  totalCount: number;
  hasNextPage: boolean;
  hasPreviousPage: boolean;
}

export async function findItemsByTagIdPaginated(
  tagId: string,
  limit: number = 10,
  offset: number = 0
): Promise<PaginatedResult<Item>> {
  const db = await getDb();
  
  // Get total count
  const countResult = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .innerJoin(items, eq(tagInstances.nodeId, items.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'item'),
        eq(items.deleted, false)
      )
    );
  const totalCount = countResult[0]?.count ?? 0;
  
  // Get paginated items
  const data = await db
    .select({
      id: items.id,
      workspaceId: items.workspaceId,
      name: items.name,
      description: items.description,
      quantity: items.quantity,
      condition: items.condition,
      favorite: items.favorite,
      privacy: items.privacy,
      asset: items.asset,
      assetType: items.assetType,
      rfidTag: items.rfidTag,
      categoryId: items.categoryId,
      locationId: items.locationId,
      parentId: items.parentId,
      ownerId: items.ownerId,
      createdById: items.createdById,
      updatedById: items.updatedById,
      createdAt: items.createdAt,
      updatedAt: items.updatedAt,
      accessedAt: items.accessedAt,
      deleted: items.deleted,
      deletedAt: items.deletedAt,
    })
    .from(tagInstances)
    .innerJoin(items, eq(tagInstances.nodeId, items.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'item'),
        eq(items.deleted, false)
      )
    )
    .orderBy(items.name)
    .limit(limit)
    .offset(offset);
  
  return {
    data,
    totalCount,
    hasNextPage: offset + limit < totalCount,
    hasPreviousPage: offset > 0,
  };
}

export async function findCategoriesByTagIdPaginated(
  tagId: string,
  limit: number = 10,
  offset: number = 0
): Promise<PaginatedResult<Category>> {
  const db = await getDb();
  
  const countResult = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .innerJoin(categories, eq(tagInstances.nodeId, categories.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'category'),
        eq(categories.deleted, false)
      )
    );
  const totalCount = countResult[0]?.count ?? 0;
  
  const data = await db
    .select({
      id: categories.id,
      workspaceId: categories.workspaceId,
      name: categories.name,
      description: categories.description,
      privacy: categories.privacy,
      asset: categories.asset,
      assetType: categories.assetType,
      favorite: categories.favorite,
      ownerId: categories.ownerId,
      createdById: categories.createdById,
      updatedById: categories.updatedById,
      createdAt: categories.createdAt,
      updatedAt: categories.updatedAt,
      deleted: categories.deleted,
      deletedAt: categories.deletedAt,
    })
    .from(tagInstances)
    .innerJoin(categories, eq(tagInstances.nodeId, categories.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'category'),
        eq(categories.deleted, false)
      )
    )
    .orderBy(categories.name)
    .limit(limit)
    .offset(offset);
  
  return {
    data,
    totalCount,
    hasNextPage: offset + limit < totalCount,
    hasPreviousPage: offset > 0,
  };
}

export async function findLocationsByTagIdPaginated(
  tagId: string,
  limit: number = 10,
  offset: number = 0
): Promise<PaginatedResult<Location>> {
  const db = await getDb();
  
  const countResult = await db
    .select({ count: sql<number>`count(*)::int` })
    .from(tagInstances)
    .innerJoin(locations, eq(tagInstances.nodeId, locations.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'location'),
        eq(locations.deleted, false)
      )
    );
  const totalCount = countResult[0]?.count ?? 0;
  
  const data = await db
    .select({
      id: locations.id,
      workspaceId: locations.workspaceId,
      name: locations.name,
      description: locations.description,
      privacy: locations.privacy,
      asset: locations.asset,
      assetType: locations.assetType,
      favorite: locations.favorite,
      ownerId: locations.ownerId,
      createdById: locations.createdById,
      updatedById: locations.updatedById,
      createdAt: locations.createdAt,
      updatedAt: locations.updatedAt,
      deleted: locations.deleted,
      deletedAt: locations.deletedAt,
    })
    .from(tagInstances)
    .innerJoin(locations, eq(tagInstances.nodeId, locations.id))
    .where(
      and(
        eq(tagInstances.tagId, tagId),
        eq(tagInstances.nodeType, 'location'),
        eq(locations.deleted, false)
      )
    )
    .orderBy(locations.name)
    .limit(limit)
    .offset(offset);
  
  return {
    data,
    totalCount,
    hasNextPage: offset + limit < totalCount,
    hasPreviousPage: offset > 0,
  };
}
```

**Step 3: Verify build compiles**

Run: `pnpm build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add itemize-graphql/src/repo/tags.ts
git commit -m "feat(tags): add paginated find functions for tagged entities"
```

---

## Task 3: Update GraphQL Schema

**Files:**
- Modify: `itemize-graphql/src/graphql/schema.ts`

**Step 1: Update tag query signature**

Find line ~73 (the tag query) and change:

```graphql
tag(id: ID!): Tag
```

To:

```graphql
tag(workspaceId: ID!, id: ID!): Tag
```

**Step 2: Add new result types**

Add after the `PageInfo` type definition (around line 466):

```graphql
type TaggedItemsResult {
  items: [Item!]!
  totalCount: Int!
  pageInfo: PageInfo!
}

type TaggedCategoriesResult {
  categories: [Category!]!
  totalCount: Int!
  pageInfo: PageInfo!
}

type TaggedLocationsResult {
  locations: [Location!]!
  totalCount: Int!
  pageInfo: PageInfo!
}
```

**Step 3: Extend Tag type**

Find the Tag type definition (lines ~278-285) and update it:

```graphql
type Tag {
  id: ID!
  workspaceId: ID!
  workspace: Workspace!
  name: String!
  color: String!
  usageCount: Int!
  itemCount: Int!
  categoryCount: Int!
  locationCount: Int!
  items(limit: Int, offset: Int): TaggedItemsResult!
  categories(limit: Int, offset: Int): TaggedCategoriesResult!
  locations(limit: Int, offset: Int): TaggedLocationsResult!
}
```

**Step 4: Verify build compiles**

Run: `pnpm build`
Expected: Build succeeds (resolvers will have type errors until we update them)

**Step 5: Commit**

```bash
git add itemize-graphql/src/graphql/schema.ts
git commit -m "feat(tags): extend Tag type with counts and paginated entity fields"
```

---

## Task 4: Update Tag Query Resolver

**Files:**
- Modify: `itemize-graphql/src/graphql/resolvers.ts`

**Step 1: Update the tag query resolver**

Find the `tag` query resolver (around line 420-427) and update:

```typescript
tag: async (
  _parent: unknown,
  args: { workspaceId: string; id: string },
  context: Context
) => {
  requireAuth(context.auth);
  const validatedArgs = validate(idWithWorkspaceSchema, args);
  await requireWorkspaceMembership(context.auth, validatedArgs.workspaceId);
  const tag = await findTagById(validatedArgs.id);
  if (!tag) return null;
  // Verify tag belongs to requested workspace
  if (tag.workspaceId !== validatedArgs.workspaceId) return null;
  return tag;
},
```

**Step 2: Add validation schema import if needed**

Check if `idWithWorkspaceSchema` exists in validation/schemas.ts. If not, we'll create it in the next step.

**Step 3: Verify build compiles**

Run: `pnpm build`
Expected: May have errors if schema doesn't exist - will fix in next task

**Step 4: Commit**

```bash
git add itemize-graphql/src/graphql/resolvers.ts
git commit -m "feat(tags): update tag query to require workspaceId"
```

---

## Task 5: Add Validation Schema (if needed)

**Files:**
- Modify: `itemize-graphql/src/validation/schemas.ts`

**Step 1: Check if idWithWorkspaceSchema exists**

Search for `idWithWorkspaceSchema` in the file. If it doesn't exist, add it:

```typescript
export const idWithWorkspaceSchema = z.object({
  id: uuidSchema,
  workspaceId: uuidSchema,
});
```

**Step 2: Verify build compiles**

Run: `pnpm build`
Expected: Build succeeds

**Step 3: Commit (if changes made)**

```bash
git add itemize-graphql/src/validation/schemas.ts
git commit -m "feat(tags): add idWithWorkspaceSchema validation"
```

---

## Task 6: Add Tag Field Resolvers

**Files:**
- Modify: `itemize-graphql/src/graphql/resolvers.ts`

**Step 1: Add imports for new repo functions**

Update the imports from tags repo:

```typescript
import {
  findTagById,
  findTagsByWorkspaceId,
  findTagsByIds,
  createTag,
  updateTag,
  deleteTag,
  findTagInstancesByTagId,
  createTagInstance,
  deleteTagInstanceByTagAndNode,
  createTagInstancesBulk,
  deleteTagInstancesBulk,
  countItemsByTagId,
  countCategoriesByTagId,
  countLocationsByTagId,
  findItemsByTagIdPaginated,
  findCategoriesByTagIdPaginated,
  findLocationsByTagIdPaginated,
} from '../repo/tags.js';
```

**Step 2: Add new Tag field resolvers**

Find the existing `Tag` resolver object (around line 1456) and extend it:

```typescript
Tag: {
  workspace: async (parent: any, _args: unknown, context: Context) => {
    const result = await context.loaders.workspaces.load(parent.workspaceId);
    if (result instanceof Error) throw result;
    return result;
  },
  usageCount: async (parent: any) => {
    const instances = await findTagInstancesByTagId(parent.id);
    return instances.length;
  },
  itemCount: async (parent: any) => {
    return countItemsByTagId(parent.id);
  },
  categoryCount: async (parent: any) => {
    return countCategoriesByTagId(parent.id);
  },
  locationCount: async (parent: any) => {
    return countLocationsByTagId(parent.id);
  },
  items: async (
    parent: any,
    args: { limit?: number; offset?: number }
  ) => {
    const limit = args.limit ?? 10;
    const offset = args.offset ?? 0;
    const result = await findItemsByTagIdPaginated(parent.id, limit, offset);
    const totalPages = Math.ceil(result.totalCount / limit);
    const currentPage = Math.floor(offset / limit) + 1;
    return {
      items: result.data,
      totalCount: result.totalCount,
      pageInfo: {
        hasNextPage: result.hasNextPage,
        hasPreviousPage: result.hasPreviousPage,
        totalPages,
        currentPage,
      },
    };
  },
  categories: async (
    parent: any,
    args: { limit?: number; offset?: number }
  ) => {
    const limit = args.limit ?? 10;
    const offset = args.offset ?? 0;
    const result = await findCategoriesByTagIdPaginated(parent.id, limit, offset);
    const totalPages = Math.ceil(result.totalCount / limit);
    const currentPage = Math.floor(offset / limit) + 1;
    return {
      categories: result.data,
      totalCount: result.totalCount,
      pageInfo: {
        hasNextPage: result.hasNextPage,
        hasPreviousPage: result.hasPreviousPage,
        totalPages,
        currentPage,
      },
    };
  },
  locations: async (
    parent: any,
    args: { limit?: number; offset?: number }
  ) => {
    const limit = args.limit ?? 10;
    const offset = args.offset ?? 0;
    const result = await findLocationsByTagIdPaginated(parent.id, limit, offset);
    const totalPages = Math.ceil(result.totalCount / limit);
    const currentPage = Math.floor(offset / limit) + 1;
    return {
      locations: result.data,
      totalCount: result.totalCount,
      pageInfo: {
        hasNextPage: result.hasNextPage,
        hasPreviousPage: result.hasPreviousPage,
        totalPages,
        currentPage,
      },
    };
  },
},
```

**Step 3: Verify build compiles**

Run: `pnpm build`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add itemize-graphql/src/graphql/resolvers.ts
git commit -m "feat(tags): add field resolvers for counts and paginated entities"
```

---

## Task 7: Write Backend Tests

**Files:**
- Create: `itemize-graphql/tests/unit/repo/tags-pagination.test.ts`

**Step 1: Create test file**

```typescript
import { describe, it, expect, beforeEach } from 'vitest';
import {
  useDatabaseTest,
  createTestUser,
  createTestWorkspace,
} from '../../helpers/database.js';
import {
  countItemsByTagId,
  countCategoriesByTagId,
  countLocationsByTagId,
  findItemsByTagIdPaginated,
  findCategoriesByTagIdPaginated,
  findLocationsByTagIdPaginated,
  createTag,
  createTagInstance,
} from '../../../src/repo/tags.js';
import { createItem } from '../../../src/repo/items.js';
import { createCategory } from '../../../src/repo/categories.js';
import { createLocation } from '../../../src/repo/locations.js';
import { v4 as uuidv4 } from 'uuid';

describe('Tags Pagination Repository', () => {
  useDatabaseTest();

  let workspaceId: string;
  let userId: string;
  let tagId: string;

  beforeEach(async () => {
    const { user } = await createTestUser({ email: 'test@example.com' });
    userId = user.id;
    const { workspace } = await createTestWorkspace(userId, { name: 'Test Workspace' });
    workspaceId = workspace.id;

    // Create a test tag
    const tag = await createTag({
      id: uuidv4(),
      workspaceId,
      name: 'Test Tag',
      color: '#ff0000',
    });
    tagId = tag.id;
  });

  describe('countItemsByTagId', () => {
    it('should return 0 when no items are tagged', async () => {
      const count = await countItemsByTagId(tagId);
      expect(count).toBe(0);
    });

    it('should count only items with the given tag', async () => {
      // Create items
      const item1 = await createItem({
        id: uuidv4(),
        workspaceId,
        name: 'Item 1',
        ownerId: userId,
        createdById: userId,
        updatedById: userId,
      });
      const item2 = await createItem({
        id: uuidv4(),
        workspaceId,
        name: 'Item 2',
        ownerId: userId,
        createdById: userId,
        updatedById: userId,
      });

      // Tag only one item
      await createTagInstance({
        tagId,
        nodeType: 'item',
        nodeId: item1.id,
      });

      const count = await countItemsByTagId(tagId);
      expect(count).toBe(1);
    });
  });

  describe('findItemsByTagIdPaginated', () => {
    it('should return paginated items', async () => {
      // Create 3 items and tag them
      for (let i = 0; i < 3; i++) {
        const item = await createItem({
          id: uuidv4(),
          workspaceId,
          name: `Item ${i}`,
          ownerId: userId,
          createdById: userId,
          updatedById: userId,
        });
        await createTagInstance({
          tagId,
          nodeType: 'item',
          nodeId: item.id,
        });
      }

      // Get first page
      const result = await findItemsByTagIdPaginated(tagId, 2, 0);
      expect(result.data).toHaveLength(2);
      expect(result.totalCount).toBe(3);
      expect(result.hasNextPage).toBe(true);
      expect(result.hasPreviousPage).toBe(false);

      // Get second page
      const page2 = await findItemsByTagIdPaginated(tagId, 2, 2);
      expect(page2.data).toHaveLength(1);
      expect(page2.hasNextPage).toBe(false);
      expect(page2.hasPreviousPage).toBe(true);
    });
  });
});
```

**Step 2: Run test**

Run: `pnpm vitest run tests/unit/repo/tags-pagination.test.ts`
Expected: All tests pass

**Step 3: Commit**

```bash
git add itemize-graphql/tests/unit/repo/tags-pagination.test.ts
git commit -m "test(tags): add pagination repository tests"
```

---

## Task 8: Implement useTagById Hook

**Files:**
- Modify: `itemize-web/src/hooks/tags/use-tag-by-id.ts`

**Step 1: Implement the hook**

Replace the TODO with:

```typescript
import { useQuery, type UseQueryOptions } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { tagKeys } from '@/lib/query-keys';

const tagByIdQuery = `
  query TagById($workspaceId: ID!, $id: ID!) {
    tag(workspaceId: $workspaceId, id: $id) {
      id
      workspaceId
      name
      color
      usageCount
      itemCount
      categoryCount
      locationCount
    }
  }
`;

export interface TagWithCounts {
  id: string;
  workspaceId: string;
  name: string;
  color: string;
  usageCount: number;
  itemCount: number;
  categoryCount: number;
  locationCount: number;
}

interface GraphQLTagByIdResponse {
  tag: TagWithCounts | null;
}

export function useTagById(
  workspaceId: string | undefined,
  id: string,
  options?: Partial<Pick<UseQueryOptions<TagWithCounts | null>, 'enabled'>>
) {
  return useQuery<TagWithCounts | null>({
    queryKey: tagKeys.detail(id),
    queryFn: async () => {
      const data = await graphqlClient.request<GraphQLTagByIdResponse>(tagByIdQuery, {
        workspaceId,
        id,
      });
      return data.tag;
    },
    enabled: !!workspaceId && !!id && (options?.enabled ?? true),
  });
}
```

**Step 2: Add tagKeys.detail if not exists**

Check `src/lib/query-keys.ts` and add if needed:

```typescript
export const tagKeys = {
  all: () => ['tags'] as const,
  list: (workspaceId: string | number) => ['tags', workspaceId] as const,
  detail: (id: string | number) => ['tag', id] as const,
};
```

**Step 3: Update index.ts exports**

In `src/hooks/tags/index.ts`, add:

```typescript
export * from './use-tag-by-id';
```

**Step 4: Verify frontend builds**

Run: `pnpm build` (in itemize-web)
Expected: Build succeeds

**Step 5: Commit**

```bash
git add itemize-web/src/hooks/tags/use-tag-by-id.ts itemize-web/src/hooks/tags/index.ts itemize-web/src/lib/query-keys.ts
git commit -m "feat(tags): implement useTagById hook"
```

---

## Task 9: Implement useTaggedItems Hook

**Files:**
- Create: `itemize-web/src/hooks/tags/use-tagged-items.ts`

**Step 1: Create the hook file**

```typescript
import { useQuery, keepPreviousData } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';

const taggedItemsQuery = `
  query TaggedItems($workspaceId: ID!, $id: ID!, $limit: Int, $offset: Int) {
    tag(workspaceId: $workspaceId, id: $id) {
      items(limit: $limit, offset: $offset) {
        items {
          id
          name
          description
          quantity
          condition
          favorite
          categoryId
          locationId
          createdAt
          updatedAt
        }
        totalCount
        pageInfo {
          hasNextPage
          hasPreviousPage
          totalPages
          currentPage
        }
      }
    }
  }
`;

export interface TaggedItem {
  id: string;
  name: string;
  description: string | null;
  quantity: number;
  condition: string | null;
  favorite: boolean;
  categoryId: string | null;
  locationId: string | null;
  createdAt: string;
  updatedAt: string;
}

export interface PageInfo {
  hasNextPage: boolean;
  hasPreviousPage: boolean;
  totalPages: number;
  currentPage: number;
}

export interface TaggedItemsResult {
  items: TaggedItem[];
  totalCount: number;
  pageInfo: PageInfo;
}

interface GraphQLTaggedItemsResponse {
  tag: {
    items: {
      items: TaggedItem[];
      totalCount: number;
      pageInfo: PageInfo;
    };
  } | null;
}

export function useTaggedItems(
  workspaceId: string | undefined,
  tagId: string,
  page: number = 1,
  pageSize: number = 10
) {
  const offset = (page - 1) * pageSize;

  return useQuery<TaggedItemsResult>({
    queryKey: ['tag', tagId, 'items', page, pageSize],
    queryFn: async () => {
      const data = await graphqlClient.request<GraphQLTaggedItemsResponse>(taggedItemsQuery, {
        workspaceId,
        id: tagId,
        limit: pageSize,
        offset,
      });

      if (!data.tag) {
        return { items: [], totalCount: 0, pageInfo: { hasNextPage: false, hasPreviousPage: false, totalPages: 0, currentPage: 1 } };
      }

      return data.tag.items;
    },
    enabled: !!workspaceId && !!tagId,
    placeholderData: keepPreviousData,
  });
}
```

**Step 2: Export from index.ts**

Add to `src/hooks/tags/index.ts`:

```typescript
export * from './use-tagged-items';
```

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/tags/use-tagged-items.ts itemize-web/src/hooks/tags/index.ts
git commit -m "feat(tags): implement useTaggedItems hook"
```

---

## Task 10: Implement useTaggedCategories Hook

**Files:**
- Create: `itemize-web/src/hooks/tags/use-tagged-categories.ts`

**Step 1: Create the hook file**

```typescript
import { useQuery, keepPreviousData } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import type { PageInfo } from './use-tagged-items';

const taggedCategoriesQuery = `
  query TaggedCategories($workspaceId: ID!, $id: ID!, $limit: Int, $offset: Int) {
    tag(workspaceId: $workspaceId, id: $id) {
      categories(limit: $limit, offset: $offset) {
        categories {
          id
          name
          description
          privacy
          favorite
          createdAt
          updatedAt
        }
        totalCount
        pageInfo {
          hasNextPage
          hasPreviousPage
          totalPages
          currentPage
        }
      }
    }
  }
`;

export interface TaggedCategory {
  id: string;
  name: string;
  description: string | null;
  privacy: string;
  favorite: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface TaggedCategoriesResult {
  categories: TaggedCategory[];
  totalCount: number;
  pageInfo: PageInfo;
}

interface GraphQLTaggedCategoriesResponse {
  tag: {
    categories: {
      categories: TaggedCategory[];
      totalCount: number;
      pageInfo: PageInfo;
    };
  } | null;
}

export function useTaggedCategories(
  workspaceId: string | undefined,
  tagId: string,
  page: number = 1,
  pageSize: number = 10
) {
  const offset = (page - 1) * pageSize;

  return useQuery<TaggedCategoriesResult>({
    queryKey: ['tag', tagId, 'categories', page, pageSize],
    queryFn: async () => {
      const data = await graphqlClient.request<GraphQLTaggedCategoriesResponse>(taggedCategoriesQuery, {
        workspaceId,
        id: tagId,
        limit: pageSize,
        offset,
      });

      if (!data.tag) {
        return { categories: [], totalCount: 0, pageInfo: { hasNextPage: false, hasPreviousPage: false, totalPages: 0, currentPage: 1 } };
      }

      return data.tag.categories;
    },
    enabled: !!workspaceId && !!tagId,
    placeholderData: keepPreviousData,
  });
}
```

**Step 2: Export from index.ts**

Add to `src/hooks/tags/index.ts`:

```typescript
export * from './use-tagged-categories';
```

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/tags/use-tagged-categories.ts itemize-web/src/hooks/tags/index.ts
git commit -m "feat(tags): implement useTaggedCategories hook"
```

---

## Task 11: Implement useTaggedLocations Hook

**Files:**
- Create: `itemize-web/src/hooks/tags/use-tagged-locations.ts`

**Step 1: Create the hook file**

```typescript
import { useQuery, keepPreviousData } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import type { PageInfo } from './use-tagged-items';

const taggedLocationsQuery = `
  query TaggedLocations($workspaceId: ID!, $id: ID!, $limit: Int, $offset: Int) {
    tag(workspaceId: $workspaceId, id: $id) {
      locations(limit: $limit, offset: $offset) {
        locations {
          id
          name
          description
          privacy
          favorite
          createdAt
          updatedAt
        }
        totalCount
        pageInfo {
          hasNextPage
          hasPreviousPage
          totalPages
          currentPage
        }
      }
    }
  }
`;

export interface TaggedLocation {
  id: string;
  name: string;
  description: string | null;
  privacy: string;
  favorite: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface TaggedLocationsResult {
  locations: TaggedLocation[];
  totalCount: number;
  pageInfo: PageInfo;
}

interface GraphQLTaggedLocationsResponse {
  tag: {
    locations: {
      locations: TaggedLocation[];
      totalCount: number;
      pageInfo: PageInfo;
    };
  } | null;
}

export function useTaggedLocations(
  workspaceId: string | undefined,
  tagId: string,
  page: number = 1,
  pageSize: number = 10
) {
  const offset = (page - 1) * pageSize;

  return useQuery<TaggedLocationsResult>({
    queryKey: ['tag', tagId, 'locations', page, pageSize],
    queryFn: async () => {
      const data = await graphqlClient.request<GraphQLTaggedLocationsResponse>(taggedLocationsQuery, {
        workspaceId,
        id: tagId,
        limit: pageSize,
        offset,
      });

      if (!data.tag) {
        return { locations: [], totalCount: 0, pageInfo: { hasNextPage: false, hasPreviousPage: false, totalPages: 0, currentPage: 1 } };
      }

      return data.tag.locations;
    },
    enabled: !!workspaceId && !!tagId,
    placeholderData: keepPreviousData,
  });
}
```

**Step 2: Export from index.ts**

Add to `src/hooks/tags/index.ts`:

```typescript
export * from './use-tagged-locations';
```

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/tags/use-tagged-locations.ts itemize-web/src/hooks/tags/index.ts
git commit -m "feat(tags): implement useTaggedLocations hook"
```

---

## Task 12: Implement /tags List Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/tags/index.tsx`

**Step 1: Implement the list page**

```typescript
import * as React from 'react';
import { createFileRoute, Link } from '@tanstack/react-router';
import { useApp } from '@/components/providers/app-context';
import { useTagsByWorkspace } from '@/hooks/tags';
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { IconTag } from '@tabler/icons-react';

export const Route = createFileRoute('/_app/_layout/tags/')({
  component: TagsListPage,
});

function TagsListPage() {
  const { activeWorkspace } = useApp();
  const { data: tags, isLoading } = useTagsByWorkspace(activeWorkspace?.id ?? '');

  if (isLoading) {
    return (
      <div className="h-full flex flex-col p-6 space-y-6">
        <div>
          <h1 className="text-2xl font-bold">Tags</h1>
          <p className="text-muted-foreground">Loading tags...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="h-full flex flex-col p-6 space-y-6">
      <div>
        <h1 className="text-2xl font-bold">Tags</h1>
        <p className="text-muted-foreground">
          Manage and browse all tags in your workspace
        </p>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>All Tags</CardTitle>
          <CardDescription>
            {tags?.length ?? 0} tag{tags?.length === 1 ? '' : 's'} in this workspace
          </CardDescription>
        </CardHeader>
        <CardContent>
          {!tags || tags.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-12 text-center">
              <IconTag className="h-12 w-12 text-muted-foreground mb-4" />
              <p className="text-muted-foreground">No tags yet</p>
              <p className="text-sm text-muted-foreground mt-1">
                Tags can be created when editing items, categories, or locations
              </p>
            </div>
          ) : (
            <div className="space-y-2">
              {tags.map((tag) => (
                <Link
                  key={tag.id}
                  to="/tags/$id"
                  params={{ id: tag.id }}
                  className="flex items-center justify-between p-3 rounded-lg border hover:bg-muted/50 transition-colors"
                >
                  <div className="flex items-center gap-3">
                    <div
                      className="w-3 h-3 rounded-full"
                      style={{ backgroundColor: tag.color }}
                    />
                    <span className="font-medium">{tag.name}</span>
                  </div>
                  <Badge variant="secondary">
                    {tag.usageCount} use{tag.usageCount === 1 ? '' : 's'}
                  </Badge>
                </Link>
              ))}
            </div>
          )}
        </CardContent>
      </Card>
    </div>
  );
}
```

**Step 2: Verify frontend builds**

Run: `pnpm build` (in itemize-web)
Expected: Build succeeds

**Step 3: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/tags/index.tsx
git commit -m "feat(tags): implement /tags list page"
```

---

## Task 13: Implement /tags/$id Detail Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/tags/$id.tsx`

**Step 1: Implement the detail page**

```typescript
import * as React from 'react';
import { createFileRoute, useNavigate, Link } from '@tanstack/react-router';
import { useQueryClient } from '@tanstack/react-query';
import { useApp } from '@/components/providers';
import { useTagById, useTaggedItems, useTaggedCategories, useTaggedLocations } from '@/hooks/tags';
import { useRemoveTag } from '@/hooks/tags';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Checkbox } from '@/components/ui/checkbox';
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from '@/components/ui/alert-dialog';
import { EditTagDialog } from '@/components/tags/edit-tag-dialog';
import { DeleteTagDialog } from '@/components/tags/delete-tag-dialog';
import { NotFoundPage } from '@/components/errors/error-page';
import { IconEdit, IconTrash, IconTagOff } from '@tabler/icons-react';
import { toast } from 'sonner';

export const Route = createFileRoute('/_app/_layout/tags/$id')({
  component: TagDetailPage,
});

function TagDetailPage() {
  const { id } = Route.useParams();
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const { activeWorkspace } = useApp();

  const { data: tag, isLoading } = useTagById(activeWorkspace?.id, id);
  const removeTag = useRemoveTag();

  // Pagination state for each tab
  const [itemsPage, setItemsPage] = React.useState(1);
  const [categoriesPage, setCategoriesPage] = React.useState(1);
  const [locationsPage, setLocationsPage] = React.useState(1);

  // Selection state for each tab
  const [selectedItems, setSelectedItems] = React.useState<Set<string>>(new Set());
  const [selectedCategories, setSelectedCategories] = React.useState<Set<string>>(new Set());
  const [selectedLocations, setSelectedLocations] = React.useState<Set<string>>(new Set());

  // Dialog state
  const [showEditDialog, setShowEditDialog] = React.useState(false);
  const [showDeleteDialog, setShowDeleteDialog] = React.useState(false);
  const [showRemoveConfirm, setShowRemoveConfirm] = React.useState<{
    type: 'item' | 'category' | 'location';
    ids: string[];
  } | null>(null);

  // Fetch tagged entities
  const { data: itemsData } = useTaggedItems(activeWorkspace?.id, id, itemsPage);
  const { data: categoriesData } = useTaggedCategories(activeWorkspace?.id, id, categoriesPage);
  const { data: locationsData } = useTaggedLocations(activeWorkspace?.id, id, locationsPage);

  const handleRemoveTagFromSelected = async (type: 'item' | 'category' | 'location', ids: string[]) => {
    try {
      await Promise.all(
        ids.map((nodeId) =>
          removeTag.mutateAsync({
            tagId: id,
            nodeType: type,
            nodeId,
          })
        )
      );
      
      // Clear selection
      if (type === 'item') setSelectedItems(new Set());
      if (type === 'category') setSelectedCategories(new Set());
      if (type === 'location') setSelectedLocations(new Set());
      
      // Invalidate queries
      queryClient.invalidateQueries({ queryKey: ['tag', id] });
      
      toast.success(`Removed tag from ${ids.length} ${type}${ids.length === 1 ? '' : 's'}`);
    } catch (error) {
      console.error('Failed to remove tag:', error);
      toast.error('Failed to remove tag from some items');
    }
    setShowRemoveConfirm(null);
  };

  if (isLoading) {
    return (
      <div className="flex items-center justify-center flex-1">
        <p className="text-muted-foreground">Loading tag...</p>
      </div>
    );
  }

  if (!tag) {
    return <NotFoundPage resource="tag" />;
  }

  return (
    <div className="h-full flex flex-col p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-4">
          <div
            className="w-6 h-6 rounded-full"
            style={{ backgroundColor: tag.color }}
          />
          <div>
            <h1 className="text-2xl font-bold">{tag.name}</h1>
            <p className="text-muted-foreground">
              {tag.usageCount} total use{tag.usageCount === 1 ? '' : 's'}
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={() => setShowEditDialog(true)}>
            <IconEdit className="h-4 w-4 mr-2" />
            Edit
          </Button>
          <Button variant="destructive" size="sm" onClick={() => setShowDeleteDialog(true)}>
            <IconTrash className="h-4 w-4 mr-2" />
            Delete
          </Button>
        </div>
      </div>

      {/* Tabbed Content */}
      <Card className="flex-1">
        <Tabs defaultValue="items" className="h-full flex flex-col">
          <CardHeader>
            <TabsList>
              <TabsTrigger value="items">
                Items
                <Badge variant="secondary" className="ml-2">
                  {tag.itemCount}
                </Badge>
              </TabsTrigger>
              <TabsTrigger value="categories">
                Categories
                <Badge variant="secondary" className="ml-2">
                  {tag.categoryCount}
                </Badge>
              </TabsTrigger>
              <TabsTrigger value="locations">
                Locations
                <Badge variant="secondary" className="ml-2">
                  {tag.locationCount}
                </Badge>
              </TabsTrigger>
            </TabsList>
          </CardHeader>
          <CardContent className="flex-1 overflow-auto">
            {/* Items Tab */}
            <TabsContent value="items" className="mt-0">
              {selectedItems.size > 0 && (
                <div className="flex items-center gap-2 mb-4 p-2 bg-muted rounded-lg">
                  <span className="text-sm">{selectedItems.size} selected</span>
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => setShowRemoveConfirm({ type: 'item', ids: Array.from(selectedItems) })}
                  >
                    <IconTagOff className="h-4 w-4 mr-2" />
                    Remove Tag
                  </Button>
                </div>
              )}
              {itemsData && itemsData.items.length > 0 ? (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead className="w-12">
                        <Checkbox
                          checked={itemsData.items.every((i) => selectedItems.has(i.id))}
                          onCheckedChange={(checked) => {
                            if (checked) {
                              setSelectedItems(new Set(itemsData.items.map((i) => i.id)));
                            } else {
                              setSelectedItems(new Set());
                            }
                          }}
                        />
                      </TableHead>
                      <TableHead>Name</TableHead>
                      <TableHead>Quantity</TableHead>
                      <TableHead>Condition</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {itemsData.items.map((item) => (
                      <TableRow key={item.id}>
                        <TableCell>
                          <Checkbox
                            checked={selectedItems.has(item.id)}
                            onCheckedChange={(checked) => {
                              const newSet = new Set(selectedItems);
                              if (checked) {
                                newSet.add(item.id);
                              } else {
                                newSet.delete(item.id);
                              }
                              setSelectedItems(newSet);
                            }}
                          />
                        </TableCell>
                        <TableCell>
                          <Link
                            to="/items/$id"
                            params={{ id: item.id }}
                            className="text-primary hover:underline"
                          >
                            {item.name}
                          </Link>
                        </TableCell>
                        <TableCell>{item.quantity}</TableCell>
                        <TableCell>{item.condition || '-'}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              ) : (
                <div className="flex flex-col items-center justify-center py-12 text-center">
                  <p className="text-muted-foreground">No items with this tag</p>
                </div>
              )}
              {itemsData && itemsData.pageInfo.totalPages > 1 && (
                <div className="flex items-center justify-center gap-2 mt-4">
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!itemsData.pageInfo.hasPreviousPage}
                    onClick={() => setItemsPage((p) => p - 1)}
                  >
                    Previous
                  </Button>
                  <span className="text-sm text-muted-foreground">
                    Page {itemsData.pageInfo.currentPage} of {itemsData.pageInfo.totalPages}
                  </span>
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!itemsData.pageInfo.hasNextPage}
                    onClick={() => setItemsPage((p) => p + 1)}
                  >
                    Next
                  </Button>
                </div>
              )}
            </TabsContent>

            {/* Categories Tab */}
            <TabsContent value="categories" className="mt-0">
              {selectedCategories.size > 0 && (
                <div className="flex items-center gap-2 mb-4 p-2 bg-muted rounded-lg">
                  <span className="text-sm">{selectedCategories.size} selected</span>
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => setShowRemoveConfirm({ type: 'category', ids: Array.from(selectedCategories) })}
                  >
                    <IconTagOff className="h-4 w-4 mr-2" />
                    Remove Tag
                  </Button>
                </div>
              )}
              {categoriesData && categoriesData.categories.length > 0 ? (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead className="w-12">
                        <Checkbox
                          checked={categoriesData.categories.every((c) => selectedCategories.has(c.id))}
                          onCheckedChange={(checked) => {
                            if (checked) {
                              setSelectedCategories(new Set(categoriesData.categories.map((c) => c.id)));
                            } else {
                              setSelectedCategories(new Set());
                            }
                          }}
                        />
                      </TableHead>
                      <TableHead>Name</TableHead>
                      <TableHead>Privacy</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {categoriesData.categories.map((category) => (
                      <TableRow key={category.id}>
                        <TableCell>
                          <Checkbox
                            checked={selectedCategories.has(category.id)}
                            onCheckedChange={(checked) => {
                              const newSet = new Set(selectedCategories);
                              if (checked) {
                                newSet.add(category.id);
                              } else {
                                newSet.delete(category.id);
                              }
                              setSelectedCategories(newSet);
                            }}
                          />
                        </TableCell>
                        <TableCell>
                          <Link
                            to="/categories/$id"
                            params={{ id: category.id }}
                            className="text-primary hover:underline"
                          >
                            {category.name}
                          </Link>
                        </TableCell>
                        <TableCell>{category.privacy}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              ) : (
                <div className="flex flex-col items-center justify-center py-12 text-center">
                  <p className="text-muted-foreground">No categories with this tag</p>
                </div>
              )}
              {categoriesData && categoriesData.pageInfo.totalPages > 1 && (
                <div className="flex items-center justify-center gap-2 mt-4">
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!categoriesData.pageInfo.hasPreviousPage}
                    onClick={() => setCategoriesPage((p) => p - 1)}
                  >
                    Previous
                  </Button>
                  <span className="text-sm text-muted-foreground">
                    Page {categoriesData.pageInfo.currentPage} of {categoriesData.pageInfo.totalPages}
                  </span>
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!categoriesData.pageInfo.hasNextPage}
                    onClick={() => setCategoriesPage((p) => p + 1)}
                  >
                    Next
                  </Button>
                </div>
              )}
            </TabsContent>

            {/* Locations Tab */}
            <TabsContent value="locations" className="mt-0">
              {selectedLocations.size > 0 && (
                <div className="flex items-center gap-2 mb-4 p-2 bg-muted rounded-lg">
                  <span className="text-sm">{selectedLocations.size} selected</span>
                  <Button
                    variant="outline"
                    size="sm"
                    onClick={() => setShowRemoveConfirm({ type: 'location', ids: Array.from(selectedLocations) })}
                  >
                    <IconTagOff className="h-4 w-4 mr-2" />
                    Remove Tag
                  </Button>
                </div>
              )}
              {locationsData && locationsData.locations.length > 0 ? (
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead className="w-12">
                        <Checkbox
                          checked={locationsData.locations.every((l) => selectedLocations.has(l.id))}
                          onCheckedChange={(checked) => {
                            if (checked) {
                              setSelectedLocations(new Set(locationsData.locations.map((l) => l.id)));
                            } else {
                              setSelectedLocations(new Set());
                            }
                          }}
                        />
                      </TableHead>
                      <TableHead>Name</TableHead>
                      <TableHead>Privacy</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {locationsData.locations.map((location) => (
                      <TableRow key={location.id}>
                        <TableCell>
                          <Checkbox
                            checked={selectedLocations.has(location.id)}
                            onCheckedChange={(checked) => {
                              const newSet = new Set(selectedLocations);
                              if (checked) {
                                newSet.add(location.id);
                              } else {
                                newSet.delete(location.id);
                              }
                              setSelectedLocations(newSet);
                            }}
                          />
                        </TableCell>
                        <TableCell>
                          <Link
                            to="/locations/$id"
                            params={{ id: location.id }}
                            className="text-primary hover:underline"
                          >
                            {location.name}
                          </Link>
                        </TableCell>
                        <TableCell>{location.privacy}</TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              ) : (
                <div className="flex flex-col items-center justify-center py-12 text-center">
                  <p className="text-muted-foreground">No locations with this tag</p>
                </div>
              )}
              {locationsData && locationsData.pageInfo.totalPages > 1 && (
                <div className="flex items-center justify-center gap-2 mt-4">
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!locationsData.pageInfo.hasPreviousPage}
                    onClick={() => setLocationsPage((p) => p - 1)}
                  >
                    Previous
                  </Button>
                  <span className="text-sm text-muted-foreground">
                    Page {locationsData.pageInfo.currentPage} of {locationsData.pageInfo.totalPages}
                  </span>
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={!locationsData.pageInfo.hasNextPage}
                    onClick={() => setLocationsPage((p) => p + 1)}
                  >
                    Next
                  </Button>
                </div>
              )}
            </TabsContent>
          </CardContent>
        </Tabs>
      </Card>

      {/* Edit Dialog */}
      <EditTagDialog
        tag={tag}
        open={showEditDialog}
        onOpenChange={setShowEditDialog}
      />

      {/* Delete Dialog */}
      <DeleteTagDialog
        tag={tag}
        open={showDeleteDialog}
        onOpenChange={setShowDeleteDialog}
        onDeleted={() => navigate({ to: '/tags' })}
      />

      {/* Remove Tag Confirmation */}
      <AlertDialog open={!!showRemoveConfirm} onOpenChange={() => setShowRemoveConfirm(null)}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>Remove Tag</AlertDialogTitle>
            <AlertDialogDescription>
              Are you sure you want to remove this tag from {showRemoveConfirm?.ids.length}{' '}
              {showRemoveConfirm?.type}
              {showRemoveConfirm?.ids.length === 1 ? '' : 's'}?
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>Cancel</AlertDialogCancel>
            <AlertDialogAction
              onClick={() =>
                showRemoveConfirm &&
                handleRemoveTagFromSelected(showRemoveConfirm.type, showRemoveConfirm.ids)
              }
            >
              Remove
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}
```

**Step 2: Verify frontend builds**

Run: `pnpm build` (in itemize-web)
Expected: Build succeeds

**Step 3: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/tags/\$id.tsx
git commit -m "feat(tags): implement /tags/\$id detail page with tabbed entity lists"
```

---

## Task 14: End-to-End Testing

**Step 1: Start the dev environment**

Run: `./dev.sh` (from repo root)

**Step 2: Manual testing checklist**

1. Navigate to `/tags` - verify empty state or list of tags appears
2. Click on a tag - verify it navigates to `/tags/$id`
3. Verify Items/Categories/Locations tabs show correct counts
4. Click through tabs and verify data loads
5. Select items and click "Remove Tag" - verify confirmation appears
6. Confirm removal - verify items are removed and counts update
7. Click Edit - verify EditTagDialog opens and can change name/color
8. Click Delete - verify DeleteTagDialog opens with warning
9. Delete tag - verify navigation back to `/tags` list

**Step 3: Fix any issues found**

Address any bugs discovered during testing.

**Step 4: Final commit**

```bash
git add -A
git commit -m "fix: address issues from manual testing" # if any fixes needed
```

---

## Summary

This plan implements:

1. **Backend** (Tasks 1-7):
   - Count functions for items/categories/locations by tag
   - Paginated find functions for tagged entities
   - Extended GraphQL schema with new types and fields
   - Updated tag query to be workspace-scoped
   - Field resolvers for counts and paginated connections
   - Unit tests for repository functions

2. **Frontend** (Tasks 8-13):
   - `useTagById` hook for fetching single tag with counts
   - `useTaggedItems/Categories/Locations` hooks for paginated entity fetching
   - `/tags` list page with tag badges and usage counts
   - `/tags/$id` detail page with tabbed entity lists and bulk management

3. **Verification** (Task 14):
   - End-to-end manual testing of the complete feature
