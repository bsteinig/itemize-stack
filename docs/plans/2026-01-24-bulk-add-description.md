# Bulk Add Description Field Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add an opt-in description field to items on the main bulk add page.

**Architecture:** Per-item notes icon next to name field toggles visibility of a description input row below the name. X button removes description and clears value.

**Tech Stack:** React, TypeScript, Radix UI, Tabler Icons, TanStack Router

---

## Task 1: Add description fields to BulkItem type

**Files:**
- Modify: `itemize-web/src/components/bulk-add/types.ts:23-31`

**Step 1: Add description and showDescription to BulkItem interface**

```typescript
export interface BulkItem {
  tempId: string;
  name: string;
  asset?: string;
  assetType?: Asset;
  categoryId?: string; // For existing categories (real ID)
  categoryTempId?: string; // For pending categories (temp ID)
  metadata: BulkMetadataValue[];
  description?: string;
  showDescription?: boolean;
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && pnpm tsc --noEmit`
Expected: No errors (existing code doesn't require these fields)

**Step 3: Commit**

```bash
git add itemize-web/src/components/bulk-add/types.ts
git commit -m "feat(bulk-add): add description fields to BulkItem type"
```

---

## Task 2: Add description toggle icon and input to item row

**Files:**
- Modify: `itemize-web/src/components/bulk-add/bulk-add-items.tsx`

**Step 1: Add IconNotes and IconX imports**

Change line 12 from:
```typescript
import { IconPlus, IconTrash, IconChevronRight } from '@tabler/icons-react';
```
to:
```typescript
import { IconPlus, IconTrash, IconChevronRight, IconNotes, IconX } from '@tabler/icons-react';
```

**Step 2: Add handler for toggling description visibility**

After the `handleToggleExpanded` function (around line 103), add:

```typescript
const handleToggleDescription = (tempId: string) => {
  const item = location.items.find(i => i.tempId === tempId);
  if (item?.showDescription) {
    // Hide and clear description
    handleUpdateItem(tempId, { showDescription: false, description: undefined });
  } else {
    // Show description
    handleUpdateItem(tempId, { showDescription: true });
  }
};
```

**Step 3: Add notes icon button next to name input**

Find this block (lines 204-210):
```tsx
<Input
  value={item.name}
  onChange={e =>
    handleUpdateItem(item.tempId, { name: e.target.value })
  }
  className="h-8 flex-1 text-sm"
/>
```

Wrap it with a div and add the notes button:
```tsx
<div className="flex flex-1 flex-col gap-1">
  <div className="flex items-center gap-1">
    <Input
      value={item.name}
      onChange={e =>
        handleUpdateItem(item.tempId, { name: e.target.value })
      }
      className="h-8 flex-1 text-sm"
    />
    <Button
      variant="ghost"
      size="icon"
      className={`size-7 ${item.showDescription || item.description ? 'text-primary' : 'text-muted-foreground'}`}
      onClick={() => handleToggleDescription(item.tempId)}
      title={item.showDescription ? 'Hide description' : 'Add description'}
    >
      <IconNotes className="size-3.5" />
    </Button>
  </div>
  {item.showDescription && (
    <div className="flex items-center gap-1">
      <Input
        value={item.description || ''}
        onChange={e =>
          handleUpdateItem(item.tempId, { description: e.target.value })
        }
        placeholder="Description (optional)"
        className="h-7 flex-1 text-xs"
      />
      <Button
        variant="ghost"
        size="icon"
        className="size-6 text-muted-foreground hover:text-destructive"
        onClick={() => handleUpdateItem(item.tempId, { showDescription: false, description: undefined })}
        title="Remove description"
      >
        <IconX className="size-3" />
      </Button>
    </div>
  )}
</div>
```

**Step 4: Verify TypeScript compiles and UI renders**

Run: `cd itemize-web && pnpm tsc --noEmit`
Expected: No errors

Manual test: Open http://localhost:9090/add, add a location, add an item, verify notes icon appears next to name field.

**Step 5: Commit**

```bash
git add itemize-web/src/components/bulk-add/bulk-add-items.tsx
git commit -m "feat(bulk-add): add opt-in description field to item rows"
```

---

## Task 3: Pass description through in submit mutation

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/add.tsx:178-185`

**Step 1: Add description to createItem mutation call**

Find this block (lines 178-185):
```typescript
const createdItem = await createItemMutation.mutateAsync({
  name: item.name,
  asset: item.asset,
  assetType: item.assetType,
  workspaceId: activeWorkspace.id,
  locationId: realLocationId,
  categoryId: realCategoryId,
});
```

Add description:
```typescript
const createdItem = await createItemMutation.mutateAsync({
  name: item.name,
  description: item.description,
  asset: item.asset,
  assetType: item.assetType,
  workspaceId: activeWorkspace.id,
  locationId: realLocationId,
  categoryId: realCategoryId,
});
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && pnpm tsc --noEmit`
Expected: No errors (check that useCreateItem accepts description)

**Step 3: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/add.tsx
git commit -m "feat(bulk-add): include description in item creation"
```

---

## Task 4: Manual end-to-end verification

**Step 1: Test the complete flow**

1. Navigate to http://localhost:9090/add
2. Add a location
3. Add an item to the location
4. Verify notes icon appears next to name field (muted color)
5. Click notes icon - verify description input appears below name
6. Verify notes icon changes to primary color
7. Type a description
8. Click X button - verify description input disappears and value clears
9. Add description again, then save all
10. Navigate to the created item and verify description was saved

**Step 2: Verify no description still works**

1. Add another item without clicking notes icon
2. Save - verify item created without description

**Step 3: Final commit if any fixes needed**

If fixes were made:
```bash
git add -A
git commit -m "fix(bulk-add): address issues found in manual testing"
```
