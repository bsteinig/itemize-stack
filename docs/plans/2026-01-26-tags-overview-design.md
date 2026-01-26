# Tags Overview & Detail Pages Design

## Overview

Make tags more transparent and useful by adding dedicated pages to browse all tags in a workspace (`/tags`) and view details about each tag's usage (`/tags/$id`).

## Goals

- Provide visibility into all tags in a workspace at a glance
- Show which entities (items, categories, locations) are tagged with each tag
- Enable bulk management of tag assignments from the tag detail page

## Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Entity types on detail page | All (items, categories, locations) | Tags can be applied to any entity type |
| Detail page layout | Tabbed view | Keeps UI clean, focused on one type at a time |
| List page info | Simple (badge + total count) | Avoid clutter, details available on click |
| Detail page actions | Full management | Edit, delete, bulk-remove from entities |
| Data fetching | Paginated connections | Scales for large datasets |
| Query scoping | Workspace-scoped | Consistent with all other queries |

---

## GraphQL Schema Changes

### Updated Query

```graphql
# Before: tag(id: ID!): Tag
# After:
tag(workspaceId: ID!, id: ID!): Tag
```

### New Connection Types

```graphql
type TaggedItemsConnection {
  edges: [TaggedItemEdge!]!
  pageInfo: PageInfo!
  totalCount: Int!
}

type TaggedItemEdge {
  cursor: String!
  node: Item!
}

type TaggedCategoriesConnection {
  edges: [TaggedCategoryEdge!]!
  pageInfo: PageInfo!
  totalCount: Int!
}

type TaggedCategoryEdge {
  cursor: String!
  node: Category!
}

type TaggedLocationsConnection {
  edges: [TaggedLocationEdge!]!
  pageInfo: PageInfo!
  totalCount: Int!
}

type TaggedLocationEdge {
  cursor: String!
  node: Location!
}
```

### Extended Tag Type

```graphql
type Tag {
  id: ID!
  workspaceId: ID!
  workspace: Workspace!
  name: String!
  color: String!
  usageCount: Int!  # existing - total across all types
  
  # New: per-type counts for tab badges
  itemCount: Int!
  categoryCount: Int!
  locationCount: Int!
  
  # New: paginated connections
  items(first: Int, after: String): TaggedItemsConnection!
  categories(first: Int, after: String): TaggedCategoriesConnection!
  locations(first: Int, after: String): TaggedLocationsConnection!
}
```

---

## Backend Implementation

### Repository Layer (`src/repo/tags.ts`)

New functions:

```typescript
// Paginated entity queries
findItemsByTagId(
  tagId: string, 
  first?: number, 
  after?: string
): Promise<{ items: Item[]; hasNextPage: boolean; totalCount: number }>

findCategoriesByTagId(
  tagId: string, 
  first?: number, 
  after?: string
): Promise<{ categories: Category[]; hasNextPage: boolean; totalCount: number }>

findLocationsByTagId(
  tagId: string, 
  first?: number, 
  after?: string
): Promise<{ locations: Location[]; hasNextPage: boolean; totalCount: number }>

// Count queries for tab badges
countItemsByTagId(tagId: string): Promise<number>
countCategoriesByTagId(tagId: string): Promise<number>
countLocationsByTagId(tagId: string): Promise<number>
```

### Resolver Changes (`src/graphql/resolvers.ts`)

1. **Update `tag` query**: Add `workspaceId` parameter, validate workspace membership
2. **Add Tag field resolvers**:
   - `itemCount`, `categoryCount`, `locationCount` - call count repo functions
   - `items`, `categories`, `locations` - return connection objects with cursor pagination
3. **Cursor encoding**: Base64-encode entity IDs for opaque cursors

### Schema Updates (`src/graphql/schema.ts`)

1. Add connection types (TaggedItemsConnection, etc.)
2. Add edge types (TaggedItemEdge, etc.)
3. Extend Tag type with new fields
4. Update tag query signature

---

## Frontend Implementation

### Hooks (`src/hooks/tags/`)

**Update existing:**
```typescript
// src/hooks/tags/use-tag-by-id.ts (currently unimplemented)
useTagById(workspaceId: string, id: string): {
  tag: TagWithCounts | undefined;
  isLoading: boolean;
  error: Error | null;
}
```

**New hooks:**
```typescript
// src/hooks/tags/use-tagged-items.ts
useTaggedItems(tagId: string, first?: number, after?: string): {
  items: Item[];
  pageInfo: PageInfo;
  totalCount: number;
  isLoading: boolean;
  fetchNextPage: () => void;
}

// src/hooks/tags/use-tagged-categories.ts
useTaggedCategories(tagId: string, first?: number, after?: string): { ... }

// src/hooks/tags/use-tagged-locations.ts
useTaggedLocations(tagId: string, first?: number, after?: string): { ... }
```

### `/tags` List Page

**File:** `src/routes/_app/_layout/tags/index.tsx`

**Layout:**
- Page header: "Tags" title, brief description
- Card containing tag list/table
- Each row: TagBadge (color pill + name), usage count, click navigates to `/tags/$id`
- Loading skeleton during fetch
- Empty state: "No tags yet" with prompt to create one

**Data:** Uses existing `useTagsByWorkspace` hook

### `/tags/$id` Detail Page

**File:** `src/routes/_app/_layout/tags/$id.tsx`

**Header Section:**
- Tag name displayed prominently
- Color swatch indicator
- Edit button → opens `EditTagDialog`
- Delete button → opens `DeleteTagDialog` with warning

**Tabbed Content:**
- Tabs component with three tabs:
  - "Items (N)" - count badge
  - "Categories (N)" - count badge  
  - "Locations (N)" - count badge
- Active tab shows `GenericDataTable` with:
  - Columns appropriate to entity type
  - Row selection checkboxes
  - Bulk action toolbar: "Remove tag from selected"
  - Pagination controls
  - Row click → navigate to entity detail page

**Error States:**
- 404: Use `NotFoundPage` component when tag doesn't exist
- Loading: Skeleton matching page layout

---

## File Changes Summary

### Backend (itemize-graphql/)

| File | Changes |
|------|---------|
| `src/db/schema.ts` | No changes needed |
| `src/graphql/schema.ts` | Add connection types, extend Tag type, update query |
| `src/graphql/resolvers.ts` | Update tag query, add Tag field resolvers |
| `src/repo/tags.ts` | Add paginated find and count functions |
| `src/validation/schemas.ts` | No changes needed |

### Frontend (itemize-web/)

| File | Changes |
|------|---------|
| `src/hooks/tags/use-tag-by-id.ts` | Implement hook |
| `src/hooks/tags/use-tagged-items.ts` | New file |
| `src/hooks/tags/use-tagged-categories.ts` | New file |
| `src/hooks/tags/use-tagged-locations.ts` | New file |
| `src/hooks/tags/index.ts` | Export new hooks |
| `src/routes/_app/_layout/tags/index.tsx` | Implement list page |
| `src/routes/_app/_layout/tags/$id.tsx` | Implement detail page |
| `src/data/tags.ts` | Add queries/types for new GraphQL fields |

---

## Out of Scope

- Tag creation from the tags list page (use existing create flows)
- Tag merging or combining
- Tag usage analytics/history
- Nested/hierarchical tags
