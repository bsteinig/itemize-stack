# Recently Viewed Entities

**Date:** 2026-01-20  
**Status:** Approved

## Overview

Add a "Recent" section to the sidebar showing the 10 most recently viewed items, categories, and locations (mixed list). Views are tracked when navigating to detail pages, persisted per-user per-workspace, with a soft limit of 50 entries stored.

## Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| **Persistence & Scope** | Persistent, workspace-specific | Fits multi-tenant structure; history persists across sessions |
| **View Trigger** | Detail page navigation | Captures intentional navigation without noise |
| **Storage Mechanism** | New `recent_views` table | Clean, per-user, efficient queries; doesn't pollute audit history |
| **Sidebar Display** | Single mixed list | Answers "what did I just look at?" most directly |
| **Limits** | Store 50, display 10 | Allows future "view history" feature |

## Data Model

### New Table: `recent_views`

| Column | Type | Description |
|--------|------|-------------|
| `id` | integer (PK, auto) | Primary key |
| `userId` | text (FK → users) | Who viewed it |
| `workspaceId` | text (FK → workspaces) | Which workspace |
| `entityType` | text enum | `'item'`, `'category'`, or `'location'` |
| `entityId` | text | The ID of the viewed entity |
| `viewedAt` | timestamp | When it was last viewed |

**Indexes:**
- Unique on `(userId, workspaceId, entityType, entityId)` — for upsert
- On `(userId, workspaceId, viewedAt DESC)` — for efficient queries

## API Design

### GraphQL Query

```graphql
type Query {
  recentViews(workspaceId: ID!, limit: Int): [RecentView!]!
}

type RecentView {
  id: ID!
  entityType: NodeType!
  entityId: ID!
  viewedAt: String!
  entity: RecentViewEntity
}

union RecentViewEntity = Item | Category | Location
```

### GraphQL Mutation

```graphql
type Mutation {
  recordView(workspaceId: ID!, entityType: NodeType!, entityId: ID!): RecentView!
}
```

## Implementation Plan

### Phase 1: Backend - Database & Repository

**1.1 Add `recent_views` table to schema**
- File: `itemize-graphql/src/db/schema.ts`
- Add table definition with columns and indexes
- Export types `RecentView` and `NewRecentView`

**1.2 Create repository layer**
- File: `itemize-graphql/src/repo/recent-views.ts` (new)
- `recordView(userId, workspaceId, entityType, entityId)` — upsert + prune to 50
- `getRecentViews(userId, workspaceId, limit = 10)` — query ordered by `viewedAt DESC`
- `deleteRecentViewsForEntity(entityType, entityId)` — cleanup when entity deleted

**1.3 Sync schema**
- Run `db:push` to apply schema changes

### Phase 2: Backend - GraphQL API

**2.1 Add types to GraphQL schema**
- File: `itemize-graphql/src/graphql/schema.ts`
- Add `RecentView` type and `RecentViewEntity` union
- Add `recentViews` query
- Add `recordView` mutation

**2.2 Add resolvers**
- File: `itemize-graphql/src/graphql/resolvers.ts`
- Query resolver validates workspace membership, calls repo
- Mutation resolver validates membership, calls repo
- Field resolver `RecentView.entity` resolves actual entity via DataLoaders

### Phase 3: Frontend - Hooks & Data Layer

**3.1 Add query key factory**
- File: `itemize-web/src/lib/query-keys.ts`
- Add `recentViewKeys.list(workspaceId)`

**3.2 Create `useRecentViews` hook**
- File: `itemize-web/src/hooks/use-recent-views.ts` (new)
- Query with TanStack Query, transform response

**3.3 Create `useRecordView` mutation hook**
- File: `itemize-web/src/hooks/use-record-view.ts` (new)
- Fire-and-forget mutation, invalidates list on success

### Phase 4: Frontend - Integration

**4.1 Add view tracking to detail pages**
- Files: `items/$id.tsx`, `categories/$id.tsx`, `locations/$id.tsx`
- `useEffect` calls `recordView` when entity loads

**4.2 Create sidebar component**
- File: `itemize-web/src/components/layout/nav-recent.tsx` (new)
- Mixed list with type icons, links to detail pages

**4.3 Add to sidebar layout**
- File: `itemize-web/src/components/layout/app-sidebar.tsx`
- Insert `<NavRecent />` between `<NavMain />` and `<NavSecondary />`

## Files Summary

### New Files

| File | Purpose |
|------|---------|
| `itemize-graphql/src/repo/recent-views.ts` | Repository for recent views CRUD |
| `itemize-web/src/hooks/use-recent-views.ts` | Query hook for fetching recent views |
| `itemize-web/src/hooks/use-record-view.ts` | Mutation hook for recording a view |
| `itemize-web/src/components/layout/nav-recent.tsx` | Sidebar recent views component |

### Modified Files

| File | Changes |
|------|---------|
| `itemize-graphql/src/db/schema.ts` | Add `recentViews` table |
| `itemize-graphql/src/graphql/schema.ts` | Add types, query, mutation |
| `itemize-graphql/src/graphql/resolvers.ts` | Add resolvers |
| `itemize-web/src/lib/query-keys.ts` | Add `recentViewKeys` |
| `itemize-web/src/routes/_app/_layout/items/$id.tsx` | Add view tracking |
| `itemize-web/src/routes/_app/_layout/categories/$id.tsx` | Add view tracking |
| `itemize-web/src/routes/_app/_layout/locations/$id.tsx` | Add view tracking |
| `itemize-web/src/components/layout/app-sidebar.tsx` | Add NavRecent |
