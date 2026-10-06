# Unbounded Queries Worklog

This document tracks unbounded queries that need pagination or limits added. Start each session by reviewing this file and picking the next uncompleted item.

**Status Legend:** `[ ]` Todo | `[x]` Done | `[-]` Skipped/Won't Fix

---

## Critical Priority

### [x] 1. Fix Full Table Scan Bug
- **File:** `itemize-graphql/src/repo/item-history.ts:45-66`
- **Function:** `findItemHistoryDetailsByHistoryIds()`
- **Issue:** Line 53 fetches entire `itemHistoryDetails` table, then filters in memory
- **Fix:** Use `inArray(itemHistoryDetails.itemHistoryId, historyIds)` in WHERE clause
- **Notes:** FIXED - Removed the buggy function entirely (was unused). The DataLoader in `loaders/item-history.ts` already implements this correctly with `inArray()`. Also implemented:
  - Edit session coalescing (2-minute window) to debounce rapid updates
  - Added `sessionExpiresAt` column to `item_history` table
  - Added `findItemHistoryByItemIdPaginated()` with cursor-based pagination
  - Added `itemHistoryPaginated` GraphQL query with `ItemHistoryConnection` type
  - Updated tests for coalescing and pagination behavior**

---

## High Priority - Primary List Queries

### [ ] 2. Paginate findItemsByWorkspaceId
- **File:** `itemize-graphql/src/repo/items.ts:99-141`
- **Function:** `findItemsByWorkspaceId()`
- **Called From:** `Query.items` resolver, `Workspace.items` resolver
- **Frontend:** `useItemsByWorkspace` hook (`itemize-web/src/hooks/items/use-items-by-workspace.ts`)
- **Fix:** Deprecate in favor of existing `findItemsByWorkspaceIdPaginated()`, update frontend hook
- **Notes:**

### [ ] 3. Paginate findCategoriesByWorkspaceId
- **File:** `itemize-graphql/src/repo/categories.ts:35-42`
- **Function:** `findCategoriesByWorkspaceId()`
- **Called From:** `Query.categories` resolver, `Workspace.categories` resolver
- **Frontend:** `useCategoriesByWorkspace` hook (`itemize-web/src/hooks/categories/use-categories-by-workspace.ts`)
- **Fix:** Create paginated version, update resolvers and frontend
- **Notes:**

### [ ] 4. Paginate findLocationsByWorkspaceId
- **File:** `itemize-graphql/src/repo/locations.ts:28-35`
- **Function:** `findLocationsByWorkspaceId()`
- **Called From:** `Query.locations` resolver, `Workspace.locations` resolver
- **Frontend:** `useLocationsByWorkspace` hook (`itemize-web/src/hooks/locations/use-locations-by-workspace.ts`)
- **Fix:** Create paginated version, update resolvers and frontend
- **Notes:**

### [ ] 5. Paginate findDeletedItemsByWorkspaceId
- **File:** `itemize-graphql/src/repo/items.ts:78-87`
- **Function:** `findDeletedItemsByWorkspaceId()`
- **Called From:** `Query.deletedItems` resolver
- **Fix:** Add limit/offset parameters
- **Notes:**

### [ ] 6. Paginate findDeletedCategoriesByWorkspaceId
- **File:** `itemize-graphql/src/repo/categories.ts:44-51`
- **Function:** `findDeletedCategoriesByWorkspaceId()`
- **Called From:** `Query.deletedCategories` resolver
- **Fix:** Add limit/offset parameters
- **Notes:**

### [ ] 7. Paginate findDeletedLocationsByWorkspaceId
- **File:** `itemize-graphql/src/repo/locations.ts:37-44`
- **Function:** `findDeletedLocationsByWorkspaceId()`
- **Called From:** `Query.deletedLocations` resolver
- **Fix:** Add limit/offset parameters
- **Notes:**

### [ ] 8. Paginate findTagsByWorkspaceId
- **File:** `itemize-graphql/src/repo/tags.ts:28-31`
- **Function:** `findTagsByWorkspaceId()`
- **Called From:** `Query.tags` resolver
- **Fix:** Add limit/offset parameters
- **Notes:**

### [ ] 9. Paginate findItemHistoryByItemId
- **File:** `itemize-graphql/src/repo/item-history.ts:18-26`
- **Function:** `findItemHistoryByItemId()`
- **Called From:** `Query.itemHistory` resolver
- **Fix:** Add limit/offset parameters (frequently modified items could have extensive history)
- **Notes:**

---

## Medium Priority - DataLoader Batch Functions

### [ ] 10. Limit batchLoadItemsByUserId
- **File:** `itemize-graphql/src/loaders/items.ts:10-41`
- **Function:** `batchLoadItemsByUserId()`
- **Called From:** `User.items` resolver via DataLoader
- **Fix:** Add configurable limit (e.g., 100-500), or change to return count only
- **Notes:**

### [ ] 11. Limit batchLoadItemsByCategoryId
- **File:** `itemize-graphql/src/loaders/items.ts:48-88`
- **Function:** `batchLoadItemsByCategoryId()`
- **Called From:** `Category.items` resolver via DataLoader
- **Fix:** Add configurable limit, consider pagination args in GraphQL
- **Notes:**

### [ ] 12. Limit batchLoadItemsByLocationId
- **File:** `itemize-graphql/src/loaders/locations.ts:47-81`
- **Function:** `batchLoadItemsByLocationId()`
- **Called From:** `Location.items` resolver via DataLoader
- **Fix:** Add configurable limit, consider pagination args in GraphQL
- **Notes:**

### [ ] 13. Limit findTagInstancesByTagId
- **File:** `itemize-graphql/src/repo/tags.ts:78-81`
- **Function:** `findTagInstancesByTagId()`
- **Called From:** `Tag.usageCount` resolver
- **Fix:** Consider using COUNT query instead of fetching all instances
- **Notes:**

---

## Low Priority - Legacy/Unused Functions

### [x] 14. Remove or protect getAllItems
- **File:** `itemize-graphql/src/repo/items.ts:27-31`
- **Function:** `getAllItems()`
- **Status:** Not currently used in resolvers
- **Fix:** Remove if unused, or add admin-only guard with mandatory limit
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 15. Remove or protect getAllCategories
- **File:** `itemize-graphql/src/repo/categories.ts:29-33`
- **Function:** `getAllCategories()`
- **Status:** Not currently used in resolvers
- **Fix:** Remove if unused, or add admin-only guard with mandatory limit
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 16. Remove or protect getAllLocations
- **File:** `itemize-graphql/src/repo/locations.ts:22-26`
- **Function:** `getAllLocations()`
- **Status:** Not currently used in resolvers
- **Fix:** Remove if unused, or add admin-only guard with mandatory limit
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 17. Remove or protect getAllUsers
- **File:** `itemize-graphql/src/repo/users.ts:24-28`
- **Function:** `getAllUsers()`
- **Status:** Not currently used in resolvers
- **Fix:** Remove if unused, or add admin-only guard with mandatory limit
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 18. Remove or protect getAllWorkspaces
- **File:** `itemize-graphql/src/repo/workspaces.ts:16-20`
- **Function:** `getAllWorkspaces()`
- **Status:** Not currently used in resolvers
- **Fix:** Remove if unused, or add admin-only guard with mandatory limit
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 19. Limit findItemsByUserId
- **File:** `itemize-graphql/src/repo/items.ts:33-37`
- **Function:** `findItemsByUserId()`
- **Fix:** Add workspace filter and limit, or remove if redundant with DataLoader
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 20. Limit findItemsByCategoryId
- **File:** `itemize-graphql/src/repo/items.ts:39-43`
- **Function:** `findItemsByCategoryId()`
- **Fix:** Add limit, or remove if redundant with DataLoader
- **Notes:** Removed 2026-10-06; it had no production callers.

### [x] 21. Limit findItemsByLocationId
- **File:** `itemize-graphql/src/repo/items.ts:45-49`
- **Function:** `findItemsByLocationId()`
- **Fix:** Add limit, or remove if redundant with DataLoader
- **Notes:** Removed 2026-10-06; it had no production callers.

### [ ] 22. Limit findUsersInSharedWorkspaces
- **File:** `itemize-graphql/src/repo/users.ts:43-77`
- **Function:** `findUsersInSharedWorkspaces()`
- **Called From:** `Query.users` resolver
- **Fix:** Add pagination for large organizations
- **Notes:**

### [ ] 23. Limit findTagInstancesByNodeId
- **File:** `itemize-graphql/src/repo/tags.ts:70-76`
- **Function:** `findTagInstancesByNodeId()`
- **Called From:** `batchLoadTagInstancesByNode` in tags loader
- **Risk:** Low - items typically have few tags
- **Fix:** Add reasonable limit as safety measure
- **Notes:**

---

## Reference: Properly Paginated Queries (Examples)

Use these as templates for implementing pagination:

| Function | File | Pattern |
|----------|------|---------|
| `findItemsByWorkspaceIdPaginated()` | `items.ts:146-254` | Full pagination with filters, sorting, totalCount |
| `searchItems()` | `search.ts:128-184` | Simple limit parameter |
| `findItemsByTagIdPaginated()` | `tags.ts:125-191` | Limit/offset with totalCount |
| `getRecentViews()` | `recent-views.ts:81-107` | Default limit |

---

## Session Notes

Use this section to track progress across sessions:

### Session: [DATE]
- Started: Item #
- Completed: Items #
- Notes:

