# Product Polish Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Make Itemize feel complete by fixing trash recovery, simplifying settings, polishing the peek feature, and improving table states.

**Architecture:** Backend-first approach for trash recovery (repo → schema → resolvers → frontend hooks → UI). Frontend-only for settings simplification and visual polish. Peek feature requires coordinated changes across drawer components with auto-save via debounced mutations.

**Tech Stack:** Fastify/Mercurius GraphQL backend, React 19 frontend with TanStack Query, Radix UI components, Tailwind CSS.

---

## Phase 1: Trash Recovery Backend

### Task 1: Add restoreItem Repository Method

**Files:**
- Modify: `itemize-graphql/src/repo/items.ts` (after line 293)

**Step 1: Add the restore function after deleteItem**

```typescript
export async function restoreItem(id: string): Promise<boolean> {
  const db = await getDb();
  const result = await db
    .update(items)
    .set({ deleted: false, deletedAt: null })
    .where(eq(items.id, id));
  return result.changes > 0;
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-graphql/src/repo/items.ts
git commit -m "feat(repo): add restoreItem function"
```

---

### Task 2: Add restoreCategory Repository Method

**Files:**
- Modify: `itemize-graphql/src/repo/categories.ts` (after line 75)

**Step 1: Add the restore function after deleteCategory**

```typescript
export async function restoreCategory(id: string): Promise<boolean> {
  const db = await getDb();
  const result = await db
    .update(categories)
    .set({ deleted: false, deletedAt: null })
    .where(eq(categories.id, id));
  return result.changes > 0;
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-graphql/src/repo/categories.ts
git commit -m "feat(repo): add restoreCategory function"
```

---

### Task 3: Add restoreLocation Repository Method

**Files:**
- Modify: `itemize-graphql/src/repo/locations.ts` (after line 68)

**Step 1: Add the restore function after deleteLocation**

```typescript
export async function restoreLocation(id: string): Promise<boolean> {
  const db = await getDb();
  const result = await db
    .update(locations)
    .set({ deleted: false, deletedAt: null })
    .where(eq(locations.id, id));
  return result.changes > 0;
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-graphql/src/repo/locations.ts
git commit -m "feat(repo): add restoreLocation function"
```

---

### Task 4: Add Restore Mutations to GraphQL Schema

**Files:**
- Modify: `itemize-graphql/src/graphql/schema.ts` (after line 103, within Mutation type)

**Step 1: Add restore mutations after deleteItemsBulk**

Find the `deleteItemsBulk` mutation line and add after it:

```graphql
    # Restore deleted entities
    restoreItem(id: ID!): Boolean!
    restoreCategory(id: ID!): Boolean!
    restoreLocation(id: ID!): Boolean!
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors (schema is a string, resolvers will fail until next task)

**Step 3: Commit**

```bash
git add itemize-graphql/src/graphql/schema.ts
git commit -m "feat(schema): add restore mutations for items, categories, locations"
```

---

### Task 5: Add Restore Mutation Resolvers

**Files:**
- Modify: `itemize-graphql/src/graphql/resolvers.ts`

**Step 1: Update imports to include restore functions**

Find the items import block and add `restoreItem`:

```typescript
import {
  // ... existing imports
  restoreItem as restoreItemRepo,
} from '../repo/items.js';
```

Find the categories import block and add `restoreCategory`:

```typescript
import {
  // ... existing imports
  restoreCategory as restoreCategoryRepo,
} from '../repo/categories.js';
```

Find the locations import block and add `restoreLocation`:

```typescript
import {
  // ... existing imports
  restoreLocation as restoreLocationRepo,
} from '../repo/locations.js';
```

**Step 2: Add the restore mutation resolvers**

Find the `deleteItemsBulk` mutation resolver and add after it (within the Mutation object):

```typescript
    restoreItem: async (
      _parent: unknown,
      args: { id: string },
      context: Context
    ) => {
      requireAuth(context.auth);
      const validatedArgs = validate(idParamSchema, args);

      const item = await findItemById(validatedArgs.id, true); // true = include deleted
      if (!item) throw new Error('Item not found');

      await requireWorkspaceMembership(context.auth, item.workspaceId);

      return restoreItemRepo(validatedArgs.id);
    },

    restoreCategory: async (
      _parent: unknown,
      args: { id: string },
      context: Context
    ) => {
      requireAuth(context.auth);
      const validatedArgs = validate(idParamSchema, args);

      const category = await findCategoryById(validatedArgs.id, true);
      if (!category) throw new Error('Category not found');

      await requireWorkspaceMembership(context.auth, category.workspaceId);

      return restoreCategoryRepo(validatedArgs.id);
    },

    restoreLocation: async (
      _parent: unknown,
      args: { id: string },
      context: Context
    ) => {
      requireAuth(context.auth);
      const validatedArgs = validate(idParamSchema, args);

      const location = await findLocationById(validatedArgs.id, true);
      if (!location) throw new Error('Location not found');

      await requireWorkspaceMembership(context.auth, location.workspaceId);

      return restoreLocationRepo(validatedArgs.id);
    },
```

**Step 3: Update findItemById, findCategoryById, findLocationById to support includeDeleted parameter**

Check if these functions already support an `includeDeleted` parameter. If not, the resolvers may need adjustment to query deleted items directly.

**Step 4: Verify TypeScript compiles**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 5: Commit**

```bash
git add itemize-graphql/src/graphql/resolvers.ts
git commit -m "feat(resolvers): add restore mutation resolvers with auth checks"
```

---

## Phase 2: Trash Recovery Frontend

### Task 6: Create useRestoreItem Hook

**Files:**
- Create: `itemize-web/src/hooks/trash/use-restore-item.ts`

**Step 1: Create the hook file**

```typescript
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { invalidationRegistry } from '@/lib/invalidation-registry';

const restoreItemMutation = `
  mutation RestoreItem($id: ID!) {
    restoreItem(id: $id)
  }
`;

export interface RestoreItemVariables {
  id: string;
  workspaceId: string;
}

export function useRestoreItem() {
  const queryClient = useQueryClient();

  return useMutation<boolean, Error, RestoreItemVariables>({
    mutationFn: async ({ id }) => {
      const data = await graphqlClient.request<{ restoreItem: boolean }>(
        restoreItemMutation,
        { id }
      );
      return data.restoreItem;
    },
    onSuccess: (_, { id, workspaceId }) => {
      invalidationRegistry.invalidate(queryClient, 'restoreItem', {
        id,
        workspace: { id: workspaceId },
      });
    },
  });
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/trash/use-restore-item.ts
git commit -m "feat(hooks): add useRestoreItem mutation hook"
```

---

### Task 7: Create useRestoreCategory Hook

**Files:**
- Create: `itemize-web/src/hooks/trash/use-restore-category.ts`

**Step 1: Create the hook file**

```typescript
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { invalidationRegistry } from '@/lib/invalidation-registry';

const restoreCategoryMutation = `
  mutation RestoreCategory($id: ID!) {
    restoreCategory(id: $id)
  }
`;

export interface RestoreCategoryVariables {
  id: string;
  workspaceId: string;
}

export function useRestoreCategory() {
  const queryClient = useQueryClient();

  return useMutation<boolean, Error, RestoreCategoryVariables>({
    mutationFn: async ({ id }) => {
      const data = await graphqlClient.request<{ restoreCategory: boolean }>(
        restoreCategoryMutation,
        { id }
      );
      return data.restoreCategory;
    },
    onSuccess: (_, { id, workspaceId }) => {
      invalidationRegistry.invalidate(queryClient, 'restoreCategory', {
        id,
        workspace: { id: workspaceId },
      });
    },
  });
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/trash/use-restore-category.ts
git commit -m "feat(hooks): add useRestoreCategory mutation hook"
```

---

### Task 8: Create useRestoreLocation Hook

**Files:**
- Create: `itemize-web/src/hooks/trash/use-restore-location.ts`

**Step 1: Create the hook file**

```typescript
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { graphqlClient } from '@/lib/graphql-client';
import { invalidationRegistry } from '@/lib/invalidation-registry';

const restoreLocationMutation = `
  mutation RestoreLocation($id: ID!) {
    restoreLocation(id: $id)
  }
`;

export interface RestoreLocationVariables {
  id: string;
  workspaceId: string;
}

export function useRestoreLocation() {
  const queryClient = useQueryClient();

  return useMutation<boolean, Error, RestoreLocationVariables>({
    mutationFn: async ({ id }) => {
      const data = await graphqlClient.request<{ restoreLocation: boolean }>(
        restoreLocationMutation,
        { id }
      );
      return data.restoreLocation;
    },
    onSuccess: (_, { id, workspaceId }) => {
      invalidationRegistry.invalidate(queryClient, 'restoreLocation', {
        id,
        workspace: { id: workspaceId },
      });
    },
  });
}
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/hooks/trash/use-restore-location.ts
git commit -m "feat(hooks): add useRestoreLocation mutation hook"
```

---

### Task 9: Connect Trash Dialog to Restore Mutations

**Files:**
- Modify: `itemize-web/src/components/dialogs/trash-dialog.tsx`

**Step 1: Add imports for restore hooks and toast**

Add at the top of the file:

```typescript
import { useRestoreItem } from '@/hooks/trash/use-restore-item';
import { useRestoreCategory } from '@/hooks/trash/use-restore-category';
import { useRestoreLocation } from '@/hooks/trash/use-restore-location';
import { toast } from 'sonner';
```

**Step 2: Initialize hooks inside the component**

Inside the `TrashDialog` component, add:

```typescript
const restoreItem = useRestoreItem();
const restoreCategory = useRestoreCategory();
const restoreLocation = useRestoreLocation();
```

**Step 3: Replace the handleRecover function**

Replace the existing `handleRecover` function (with the TODO comment) with:

```typescript
const handleRecover = async (entity: DeletedEntity) => {
  try {
    if (entity.type === 'item') {
      await restoreItem.mutateAsync({
        id: entity.id,
        workspaceId: entity.workspace_id,
      });
    } else if (entity.type === 'category') {
      await restoreCategory.mutateAsync({
        id: entity.id,
        workspaceId: entity.workspace_id,
      });
    } else if (entity.type === 'location') {
      await restoreLocation.mutateAsync({
        id: entity.id,
        workspaceId: entity.workspace_id,
      });
    }
    toast.success(`${entity.name} restored successfully`);
  } catch (error) {
    toast.error(`Failed to restore ${entity.name}`);
  }
};
```

**Step 4: Add loading state to recover button**

Find the recover button and add disabled state during mutation:

```typescript
<Button
  variant="ghost"
  size="sm"
  onClick={() => handleRecover(entity)}
  disabled={
    restoreItem.isPending ||
    restoreCategory.isPending ||
    restoreLocation.isPending
  }
>
  {(restoreItem.isPending || restoreCategory.isPending || restoreLocation.isPending) ? (
    <Loader2 className="size-4 animate-spin" />
  ) : (
    <RotateCcw className="size-4" />
  )}
  <span className="ml-1">Recover</span>
</Button>
```

**Step 5: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 6: Commit**

```bash
git add itemize-web/src/components/dialogs/trash-dialog.tsx
git commit -m "feat(trash): connect recover button to restore mutations"
```

---

## Phase 3: Settings Simplification

### Task 10: Simplify Settings Dialog Sections

**Files:**
- Modify: `itemize-web/src/components/dialogs/settings-dialog.tsx`

**Step 1: Reduce SETTINGS_SECTIONS to only needed sections**

Replace the `SETTINGS_SECTIONS` object with:

```typescript
const SETTINGS_SECTIONS = {
  appearance: 'Appearance',
  importExport: 'Import & Export',
} as const;
```

**Step 2: Update settingsNav array**

Replace with only the two sections:

```typescript
const settingsNav: {
  key: SettingsSection;
  name: string;
  icon: React.ElementType;
}[] = [
  { key: 'appearance', name: SETTINGS_SECTIONS.appearance, icon: Palette },
  { key: 'importExport', name: SETTINGS_SECTIONS.importExport, icon: FileText },
];
```

**Step 3: Update SETTINGS_CONTENT**

Remove all placeholder sections and keep only:

```typescript
const SETTINGS_CONTENT: Record<SettingsSection, React.ReactNode> = {
  appearance: <AppearanceSettings />,
  importExport: <ImportExportSettings />,
};
```

**Step 4: Remove unused icon imports**

Remove icons that are no longer used (User, Bell, Shield, Database, Tag, MapPin, Package, Puzzle, HardDrive, etc.)

**Step 5: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: Error about missing AppearanceSettings (expected, we'll create it next)

**Step 6: Commit (WIP)**

```bash
git add itemize-web/src/components/dialogs/settings-dialog.tsx
git commit -m "refactor(settings): simplify to appearance and import/export only (WIP)"
```

---

### Task 11: Create Appearance Settings Component

**Files:**
- Create: `itemize-web/src/components/settings/appearance-settings.tsx`

**Step 1: Create the component**

```typescript
import { useTheme } from '@/components/providers/theme-provider';
import { Label } from '@/components/ui/label';
import { RadioGroup, RadioGroupItem } from '@/components/ui/radio-group';
import { Moon, Sun, Monitor } from 'lucide-react';

export function AppearanceSettings() {
  const { theme, setTheme } = useTheme();

  return (
    <div className="space-y-6">
      <div>
        <h3 className="text-lg font-semibold">Appearance</h3>
        <p className="text-sm text-muted-foreground">
          Customize how Itemize looks on your device
        </p>
      </div>

      <div className="space-y-3">
        <Label>Theme</Label>
        <RadioGroup
          value={theme}
          onValueChange={setTheme}
          className="grid grid-cols-3 gap-4"
        >
          <Label
            htmlFor="light"
            className="flex flex-col items-center justify-between rounded-md border-2 border-muted bg-popover p-4 hover:bg-accent hover:text-accent-foreground cursor-pointer [&:has([data-state=checked])]:border-primary"
          >
            <RadioGroupItem value="light" id="light" className="sr-only" />
            <Sun className="mb-3 size-6" />
            <span className="text-sm font-medium">Light</span>
          </Label>
          <Label
            htmlFor="dark"
            className="flex flex-col items-center justify-between rounded-md border-2 border-muted bg-popover p-4 hover:bg-accent hover:text-accent-foreground cursor-pointer [&:has([data-state=checked])]:border-primary"
          >
            <RadioGroupItem value="dark" id="dark" className="sr-only" />
            <Moon className="mb-3 size-6" />
            <span className="text-sm font-medium">Dark</span>
          </Label>
          <Label
            htmlFor="system"
            className="flex flex-col items-center justify-between rounded-md border-2 border-muted bg-popover p-4 hover:bg-accent hover:text-accent-foreground cursor-pointer [&:has([data-state=checked])]:border-primary"
          >
            <RadioGroupItem value="system" id="system" className="sr-only" />
            <Monitor className="mb-3 size-6" />
            <span className="text-sm font-medium">System</span>
          </Label>
        </RadioGroup>
      </div>
    </div>
  );
}
```

**Step 2: Add import to settings-dialog.tsx**

Add at the top of settings-dialog.tsx:

```typescript
import { AppearanceSettings } from '@/components/settings/appearance-settings';
```

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/components/settings/appearance-settings.tsx itemize-web/src/components/dialogs/settings-dialog.tsx
git commit -m "feat(settings): add appearance settings with theme selector"
```

---

## Phase 4: Table Polish

### Task 12: Add Skeleton Loading to Categories Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/categories/index.tsx`

**Step 1: Import Skeleton component**

Add import:

```typescript
import { Skeleton } from '@/components/ui/skeleton';
```

**Step 2: Replace text loading with skeleton**

Replace the loading state block with:

```typescript
if (isLoading) {
  return (
    <div className="flex flex-1 flex-col gap-6 p-6">
      <div>
        <Skeleton className="h-9 w-48 mb-2" />
        <Skeleton className="h-5 w-80" />
      </div>
      <div className="rounded-lg border">
        <div className="border-b p-4">
          <Skeleton className="h-10 w-64" />
        </div>
        <div className="p-4 space-y-3">
          {Array.from({ length: 5 }).map((_, i) => (
            <div key={i} className="flex items-center gap-4">
              <Skeleton className="h-10 w-10 rounded" />
              <Skeleton className="h-5 flex-1" />
              <Skeleton className="h-5 w-24" />
              <Skeleton className="h-5 w-20" />
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
```

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/categories/index.tsx
git commit -m "feat(ui): add skeleton loading state to categories page"
```

---

### Task 13: Add Skeleton Loading to Locations Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/locations/index.tsx`

**Step 1: Import Skeleton component**

Add import:

```typescript
import { Skeleton } from '@/components/ui/skeleton';
```

**Step 2: Replace text loading with skeleton**

Replace the loading state block with the same skeleton pattern as categories:

```typescript
if (isLoading) {
  return (
    <div className="flex flex-1 flex-col gap-6 p-6">
      <div>
        <Skeleton className="h-9 w-48 mb-2" />
        <Skeleton className="h-5 w-80" />
      </div>
      <div className="rounded-lg border">
        <div className="border-b p-4">
          <Skeleton className="h-10 w-64" />
        </div>
        <div className="p-4 space-y-3">
          {Array.from({ length: 5 }).map((_, i) => (
            <div key={i} className="flex items-center gap-4">
              <Skeleton className="h-10 w-10 rounded" />
              <Skeleton className="h-5 flex-1" />
              <Skeleton className="h-5 w-24" />
              <Skeleton className="h-5 w-20" />
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
```

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/locations/index.tsx
git commit -m "feat(ui): add skeleton loading state to locations page"
```

---

### Task 14: Enhance Empty State in Generic Data Table

**Files:**
- Modify: `itemize-web/src/components/datatables/generic-data-table.tsx`

**Step 1: Import an icon for empty state**

Add import:

```typescript
import { PackageOpen } from 'lucide-react';
```

**Step 2: Replace plain text empty state with enhanced version**

Find the "No results found." TableCell and replace with:

```typescript
<TableRow>
  <TableCell colSpan={columns.length} className="h-64">
    <div className="flex flex-col items-center justify-center gap-3 text-center">
      <PackageOpen className="size-12 text-muted-foreground/50" />
      <div>
        <p className="font-medium text-muted-foreground">No results found</p>
        <p className="text-sm text-muted-foreground/70">
          Try adjusting your search or filters
        </p>
      </div>
    </div>
  </TableCell>
</TableRow>
```

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/components/datatables/generic-data-table.tsx
git commit -m "feat(ui): enhance empty state in data tables with icon and better messaging"
```

---

## Phase 5: Peek Feature Polish

### Task 15: Fix Peek Button Hover with CSS Transitions

**Files:**
- Modify: `itemize-web/src/components/utils/column-factories.tsx`

**Step 1: Remove React state for hover**

Find and remove the `useState` for hover tracking:

```typescript
// Remove this line:
const [isHovered, setIsHovered] = useState(false);
```

**Step 2: Remove onMouseEnter/onMouseLeave handlers from the wrapper div**

**Step 3: Add group class to parent and CSS-based visibility**

Replace the conditional rendering `{isHovered && (...)}` with always-rendered but CSS-hidden button:

```typescript
<div className="relative group">
  <Link ...>
    {/* existing link content */}
  </Link>
  <div className="absolute top-1/2 right-2 -translate-y-1/2 opacity-0 group-hover:opacity-100 transition-opacity duration-150">
    <DrawerComponent
      entity={row.original}
      trigger={
        <Button
          variant="ghost"
          size="sm"
          className="h-7 px-2 text-muted-foreground hover:text-foreground"
        >
          <IconEye className="size-4" />
          <span className="ml-1 text-xs">Peek</span>
        </Button>
      }
    />
  </div>
</div>
```

**Step 4: Remove useState import if no longer used**

**Step 5: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 6: Commit**

```bash
git add itemize-web/src/components/utils/column-factories.tsx
git commit -m "refactor(peek): use CSS transitions instead of React state for hover"
```

---

### Task 16: Increase Peek Drawer Width

**Files:**
- Modify: `itemize-web/src/components/ui/drawer.tsx`

**Step 1: Find the right drawer width class**

Find `data-[vaul-drawer-direction=right]:sm:max-w-sm` and change to:

```typescript
data-[vaul-drawer-direction=right]:sm:max-w-md
```

**Step 2: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Commit**

```bash
git add itemize-web/src/components/ui/drawer.tsx
git commit -m "style(drawer): increase right drawer width to md (448px)"
```

---

### Task 17: Refactor Item Drawer to Read-Only with Quick Edit

**Files:**
- Modify: `itemize-web/src/components/items/item-drawer.tsx`

**Step 1: Read the current implementation**

Read the file to understand current structure.

**Step 2: Refactor to show read-only header with quick edit section**

The drawer should display:
- Header: Asset icon + Item name (read-only)
- Description (read-only)
- Quick Edit section: Quantity, Condition, Category, Location, Parent (editable with auto-save)
- Tags (read-only)
- Timestamps (read-only)
- Footer: View Full Details button

**Step 3: Add debounced auto-save using update mutation**

```typescript
import { useUpdateItem } from '@/hooks/items/use-update-item';
import { useDebouncedCallback } from 'use-debounce';
import { toast } from 'sonner';

// In component:
const updateItem = useUpdateItem();

const handleFieldChange = useDebouncedCallback(
  async (field: string, value: unknown) => {
    try {
      await updateItem.mutateAsync({
        id: item.id,
        workspaceId: item.workspaceId,
        input: { [field]: value },
      });
    } catch (error) {
      toast.error('Failed to save changes');
    }
  },
  500
);
```

**Step 4: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 5: Commit**

```bash
git add itemize-web/src/components/items/item-drawer.tsx
git commit -m "refactor(peek): convert item drawer to read-only with quick-edit fields"
```

---

### Task 18: Refactor Category Drawer to Read-Only with Quick Edit

**Files:**
- Modify: `itemize-web/src/components/categories/category-drawer.tsx`

**Step 1: Refactor to show read-only display with quick edit for parent category**

The drawer should display:
- Header: Asset icon + Category name (read-only)
- Description (read-only)
- Quick Edit section: Parent Category (editable with auto-save)
- Item count (read-only)
- Timestamps (read-only)
- Footer: View Full Details button

**Step 2: Add debounced auto-save**

Follow same pattern as Task 17.

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/components/categories/category-drawer.tsx
git commit -m "refactor(peek): convert category drawer to read-only with quick-edit parent"
```

---

### Task 19: Refactor Location Drawer to Read-Only with Quick Edit

**Files:**
- Modify: `itemize-web/src/components/locations/location-drawer.tsx`

**Step 1: Refactor to show read-only display with quick edit for parent location**

The drawer should display:
- Header: Asset icon + Location name (read-only)
- Description (read-only)
- Quick Edit section: Parent Location (editable with auto-save)
- Item count (read-only)
- Timestamps (read-only)
- Footer: View Full Details button

**Step 2: Add debounced auto-save**

Follow same pattern as Task 17.

**Step 3: Verify TypeScript compiles**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 4: Commit**

```bash
git add itemize-web/src/components/locations/location-drawer.tsx
git commit -m "refactor(peek): convert location drawer to read-only with quick-edit parent"
```

---

## Phase 6: Final Verification

### Task 20: Full Build and Type Check

**Step 1: Run full TypeScript check on backend**

Run: `cd itemize-graphql && npx tsc --noEmit`
Expected: No errors

**Step 2: Run full TypeScript check on frontend**

Run: `cd itemize-web && npx tsc --noEmit`
Expected: No errors

**Step 3: Run frontend build**

Run: `cd itemize-web && npm run build`
Expected: Build succeeds

**Step 4: Run backend build**

Run: `cd itemize-graphql && npm run build`
Expected: Build succeeds

**Step 5: Commit any final fixes**

If any issues found, fix and commit.

---

### Task 21: Manual Testing Checklist

**Trash Recovery:**
- [ ] Delete an item, category, and location
- [ ] Open trash dialog
- [ ] Click recover on each entity
- [ ] Verify entities reappear in their lists
- [ ] Verify success toasts appear

**Settings:**
- [ ] Open settings dialog
- [ ] Verify only Appearance and Import & Export sections show
- [ ] Switch theme to dark, verify it applies
- [ ] Switch theme to light, verify it applies
- [ ] Switch to system, verify it follows system preference

**Peek Feature:**
- [ ] Hover over item row, verify peek button fades in smoothly
- [ ] Click peek, verify drawer opens at larger width
- [ ] Verify read-only fields display correctly
- [ ] Change quantity, verify auto-save after blur
- [ ] Change condition, verify auto-save
- [ ] Click View Full Details, verify navigation works

**Table States:**
- [ ] Navigate to categories with no categories, verify empty state with icon
- [ ] Navigate to locations with no locations, verify empty state with icon
- [ ] Reload categories page, verify skeleton loading appears briefly

---

## Summary

| Phase | Tasks | Description |
|-------|-------|-------------|
| 1 | 1-5 | Backend restore mutations (repo, schema, resolvers) |
| 2 | 6-9 | Frontend restore hooks and trash dialog connection |
| 3 | 10-11 | Settings simplification and appearance component |
| 4 | 12-14 | Table loading skeletons and empty states |
| 5 | 15-19 | Peek feature CSS transitions and drawer refactor |
| 6 | 20-21 | Final verification and manual testing |

Total: 21 tasks across 6 phases
