# Future Improvement: Restore History Tracking

## Context

During the product polish work (2026-01-20), we implemented trash recovery functionality. The `restoreItem`, `restoreCategory`, and `restoreLocation` repository methods were added to enable recovering soft-deleted entities.

## Current State

The restore functions work correctly for their primary purpose (setting `deleted: false` and `deletedAt: null`), but they do not record history events.

## Gap Identified

The `deleteItem` function records deletion history:

```typescript
export async function deleteItem(id: string, userId: string): Promise<boolean> {
  // ... delete logic ...
  if (success) {
    await recordItemDeletion(id, userId);
  }
  return success;
}
```

The `restoreItem` function does not have equivalent history tracking:

```typescript
export async function restoreItem(id: string): Promise<boolean> {
  // ... restore logic only, no history ...
  return result.changes > 0;
}
```

## Future Work Required

To add full history tracking for restore operations:

1. **Update schema** - Add `'restored'` to the `eventType` enum in `itemize-graphql/src/db/schema/items-history.ts`

2. **Add history function** - Create `recordItemRestoration(itemId: string, userId: string)` in `itemize-graphql/src/repo/item-history.ts`

3. **Update restore functions** - Add `userId` parameter to `restoreItem`, `restoreCategory`, `restoreLocation` and call history recording

4. **Update resolvers** - Pass `userId` from auth context to restore functions

5. **Database migration** - May be needed if enum change requires migration

## Priority

Low - The core restore functionality works. History tracking is a nice-to-have for auditability but not required for the trash recovery feature to be functional.

## Related Files

- `itemize-graphql/src/repo/items.ts` - restoreItem function
- `itemize-graphql/src/repo/categories.ts` - restoreCategory function
- `itemize-graphql/src/repo/locations.ts` - restoreLocation function
- `itemize-graphql/src/repo/item-history.ts` - history recording functions
- `itemize-graphql/src/db/schema/items-history.ts` - eventType enum
