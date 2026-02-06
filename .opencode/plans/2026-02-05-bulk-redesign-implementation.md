# Bulk Add Page Redesign - Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Replace the two-column card-based bulk add UI with a single-column form + datatable layout featuring a unified entity creation form and expandable inventory table.

**Architecture:** Top-level page manages `locations[]` and `categories[]` state. A `BulkAddForm` component handles entity creation/editing with mode switching (Location/Item/Category). An `InventoryTable` displays locations with nested items using TanStack Table's expandable rows. A `CategoriesTable` displays pending categories in a collapsible section.

**Tech Stack:** React, TanStack Table (with `getExpandedRowModel`), TanStack Router, Radix UI (ToggleGroup, Collapsible, AlertDialog), Tailwind CSS

---

## Task 0: Validate TanStack Table Expandable Rows

**Purpose:** The codebase has never used `getExpandedRowModel` with nested `subRows`. Build a minimal prototype to validate the pattern before committing to the full implementation.

**Files:**
- Create: `src/components/bulk-add/v2/_prototype-expandable-table.tsx`

**Step 1: Create the prototype component**

```tsx
import { useState } from 'react';
import {
  useReactTable,
  getCoreRowModel,
  getExpandedRowModel,
  flexRender,
  type ColumnDef,
  type ExpandedState,
} from '@tanstack/react-table';
import { Button } from '@/components/ui/button';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { Icon } from '@iconify/react';

interface TestRow {
  id: string;
  name: string;
  type: 'parent' | 'child';
  subRows?: TestRow[];
}

const testData: TestRow[] = [
  {
    id: 'loc1',
    name: 'Garage',
    type: 'parent',
    subRows: [
      { id: 'item1', name: 'Toolbox', type: 'child' },
      { id: 'item2', name: 'Drill', type: 'child' },
    ],
  },
  {
    id: 'loc2',
    name: 'Office',
    type: 'parent',
    subRows: [
      { id: 'item3', name: 'MacBook', type: 'child' },
    ],
  },
];

const columns: ColumnDef<TestRow>[] = [
  {
    id: 'expander',
    header: () => null,
    cell: ({ row }) => {
      if (!row.getCanExpand()) return null;
      return (
        <Button
          variant="ghost"
          size="icon"
          className="size-6"
          onClick={row.getToggleExpandedHandler()}
        >
          <Icon
            icon="lucide:chevron-right"
            className={`size-4 transition-transform ${row.getIsExpanded() ? 'rotate-90' : ''}`}
          />
        </Button>
      );
    },
    size: 40,
  },
  {
    accessorKey: 'name',
    header: 'Name',
    cell: ({ row, getValue }) => (
      <span style={{ paddingLeft: `${row.depth * 1.5}rem` }}>
        {getValue<string>()}
      </span>
    ),
  },
  {
    accessorKey: 'type',
    header: 'Type',
  },
];

export function PrototypeExpandableTable() {
  // Start with all rows expanded
  const [expanded, setExpanded] = useState<ExpandedState>(true);

  const table = useReactTable({
    data: testData,
    columns,
    state: { expanded },
    onExpandedChange: setExpanded,
    getSubRows: (row) => row.subRows,
    getCoreRowModel: getCoreRowModel(),
    getExpandedRowModel: getExpandedRowModel(),
  });

  return (
    <div className="rounded-lg border">
      <Table>
        <TableHeader>
          {table.getHeaderGroups().map((headerGroup) => (
            <TableRow key={headerGroup.id}>
              {headerGroup.headers.map((header) => (
                <TableHead key={header.id}>
                  {header.isPlaceholder
                    ? null
                    : flexRender(header.column.columnDef.header, header.getContext())}
                </TableHead>
              ))}
            </TableRow>
          ))}
        </TableHeader>
        <TableBody>
          {table.getRowModel().rows.map((row) => (
            <TableRow
              key={row.id}
              className={row.original.type === 'parent' ? 'bg-muted/30 font-semibold' : ''}
            >
              {row.getVisibleCells().map((cell) => (
                <TableCell key={cell.id}>
                  {flexRender(cell.column.columnDef.cell, cell.getContext())}
                </TableCell>
              ))}
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </div>
  );
}
```

**Step 2: Temporarily render in add.tsx to validate**

Add at the top of the add.tsx return, inside the page container:
```tsx
import { PrototypeExpandableTable } from '@/components/bulk-add/v2/_prototype-expandable-table';

// In component:
<PrototypeExpandableTable />
```

**Step 3: Verify in browser**

Navigate to `/add`. Confirm:
- Two parent rows (Garage, Office) with expand/collapse chevrons
- Child rows nested under each parent
- All rows expanded by default (`expanded: true`)
- Clicking chevron collapses/expands children
- Parent rows have `bg-muted/30` styling, children don't

**Step 4: Delete prototype and commit**

Remove the prototype import/render from add.tsx. Keep the prototype file for reference or delete it.

```bash
git add src/components/bulk-add/v2/_prototype-expandable-table.tsx
git commit -m "spike: validate TanStack Table expandable rows pattern"
```

---

## Task 1: Create v2 Type Definitions

**Files:**
- Create: `src/components/bulk-add/v2/types.ts`
- Modify: `src/components/bulk-add/types.ts` (add `quantity`, `condition`, `description` fields)

**Step 1: Create v2/types.ts**

```typescript
import type { Asset } from '@/types/base-entity';
import type { ItemCondition } from '@/graphql/graphql';

/** Entity types that can be created via the bulk add form */
export type BulkEntityType = 'location' | 'item' | 'category';

/** Identifies which entity is being edited in the form */
export interface EditTarget {
  entityType: BulkEntityType;
  tempId: string;
  /** For items, which location they belong to */
  locationTempId?: string;
}

/** Row data for the inventory table (locations with nested items) */
export interface InventoryRow {
  id: string;
  rowType: 'location' | 'item';
  name: string;
  asset?: string;
  assetType?: Asset;
  /** True if this location references an existing workspace location */
  isExisting?: boolean;
  /** Category name for display (items only) */
  categoryName?: string;
  /** Number of metadata fields with values (items only) */
  filledProperties: number;
  /** Total number of metadata fields from category (items only) */
  totalProperties: number;
  /** Parent location tempId (items only, used to locate item for editing) */
  locationTempId?: string;
  /** Nested item rows (locations only) */
  subRows?: InventoryRow[];
}

/** Row data for the categories table */
export interface CategoryRow {
  id: string;
  name: string;
  asset?: string;
  assetType?: Asset;
  definitionCount: number;
  /** Summary like "Text, Number, Select" */
  definitionTypesSummary: string;
}

/** Form data for location creation/editing */
export interface LocationFormData {
  name: string;
  asset?: string;
  assetType?: Asset;
  description?: string;
}

/** Form data for item creation/editing */
export interface ItemFormData {
  name: string;
  asset?: string;
  assetType?: Asset;
  description?: string;
  /** Temp ID of pending location OR real ID of existing location */
  locationRef: string;
  /** Whether locationRef is a pending location (true) or existing (false) */
  isLocationPending: boolean;
  /** Real ID of existing category */
  categoryId?: string;
  /** Temp ID of pending category */
  categoryTempId?: string;
  quantity: number;
  condition?: ItemCondition;
  /** Metadata values keyed by definition tempId or real ID */
  metadata: Record<string, unknown>;
}

/** Form data for category creation/editing */
export interface CategoryFormData {
  name: string;
  asset?: string;
  assetType?: Asset;
  description?: string;
  definitions: import('../types').BulkMetadataDefinition[];
}

/** Props shared by all sub-form components */
export interface SubFormProps<T> {
  data: T;
  onChange: (updates: Partial<T>) => void;
  isEditing: boolean;
}
```

**Step 2: Extend BulkItem in types.ts**

In `src/components/bulk-add/types.ts`, add fields to `BulkItem`:

```typescript
import type { ItemCondition } from '@/graphql/graphql';

export interface BulkItem {
  tempId: string;
  name: string;
  asset?: string;
  assetType?: Asset;
  categoryId?: string;
  categoryTempId?: string;
  metadata: BulkMetadataValue[];
  description?: string;
  showDescription?: boolean;
  quantity?: number;              // ADD
  condition?: ItemCondition;      // ADD
}
```

Add fields to `BulkLocation`:

```typescript
export interface BulkLocation {
  // ... existing fields ...
  description?: string;           // ADD
}
```

Add fields to `BulkCategory`:

```typescript
export interface BulkCategory {
  // ... existing fields ...
  description?: string;           // ADD
}
```

**Step 3: Commit**

```bash
git add src/components/bulk-add/v2/types.ts src/components/bulk-add/types.ts
git commit -m "feat(bulk-add): add v2 type definitions and extend existing types"
```

---

## Task 2: Build Inventory Table

**Files:**
- Create: `src/components/bulk-add/v2/inventory-table.tsx`

**Step 1: Create the component**

```tsx
import { useState, useMemo } from 'react';
import {
  useReactTable,
  getCoreRowModel,
  getExpandedRowModel,
  flexRender,
  type ColumnDef,
  type ExpandedState,
} from '@tanstack/react-table';
import { Button } from '@/components/ui/button';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import { AssetDisplay } from '@/components/ui/asset-display';
import { Icon } from '@iconify/react';
import type { InventoryRow } from './types';
import { cn } from '@/lib/utils';

interface InventoryTableProps {
  data: InventoryRow[];
  editingId?: string;
  onRowClick: (row: InventoryRow) => void;
  onDelete: (row: InventoryRow) => void;
}

export function InventoryTable({
  data,
  editingId,
  onRowClick,
  onDelete,
}: InventoryTableProps) {
  const [expanded, setExpanded] = useState<ExpandedState>(true);

  const columns = useMemo<ColumnDef<InventoryRow>[]>(
    () => [
      {
        id: 'expander',
        header: () => null,
        cell: ({ row }) => {
          if (!row.getCanExpand()) {
            // Indent space for items
            return <div className="w-6" />;
          }
          return (
            <Button
              variant="ghost"
              size="icon"
              className="size-6"
              onClick={(e) => {
                e.stopPropagation();
                row.toggleExpanded();
              }}
            >
              <Icon
                icon="lucide:chevron-right"
                className={cn(
                  'size-4 transition-transform',
                  row.getIsExpanded() && 'rotate-90'
                )}
              />
            </Button>
          );
        },
        size: 40,
      },
      {
        id: 'name',
        header: 'Name',
        cell: ({ row }) => {
          const { asset, assetType, name, rowType, isExisting } = row.original;
          return (
            <div className="flex items-center gap-2">
              {rowType === 'location' && (
                <Icon icon="lucide:map-pin" className="size-4 text-muted-foreground" />
              )}
              {asset && assetType && (
                <AssetDisplay asset={asset} type={assetType} size="sm" />
              )}
              <span>{name}</span>
              {isExisting && (
                <span className="text-xs text-muted-foreground">(existing)</span>
              )}
            </div>
          );
        },
      },
      {
        id: 'category',
        header: 'Category',
        cell: ({ row }) => {
          if (row.original.rowType === 'location') {
            const itemCount = row.original.subRows?.length ?? 0;
            return (
              <span className="text-muted-foreground text-sm">
                {itemCount} {itemCount === 1 ? 'item' : 'items'}
              </span>
            );
          }
          return row.original.categoryName || '—';
        },
      },
      {
        id: 'properties',
        header: 'Properties',
        cell: ({ row }) => {
          if (row.original.rowType === 'location') return null;
          const { filledProperties, totalProperties } = row.original;
          if (totalProperties === 0) return '—';
          return (
            <span className="text-sm text-muted-foreground">
              {filledProperties}/{totalProperties} filled
            </span>
          );
        },
      },
      {
        id: 'actions',
        header: () => null,
        cell: ({ row }) => (
          <Button
            variant="ghost"
            size="icon"
            className="size-7 text-muted-foreground hover:text-destructive"
            onClick={(e) => {
              e.stopPropagation();
              onDelete(row.original);
            }}
          >
            <Icon icon="lucide:trash-2" className="size-4" />
          </Button>
        ),
        size: 40,
      },
    ],
    [onDelete]
  );

  const table = useReactTable({
    data,
    columns,
    state: { expanded },
    onExpandedChange: setExpanded,
    getSubRows: (row) => row.subRows,
    getRowId: (row) => row.id,
    getCoreRowModel: getCoreRowModel(),
    getExpandedRowModel: getExpandedRowModel(),
  });

  if (data.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center rounded-lg border border-dashed py-12">
        <Icon icon="lucide:package-open" className="size-12 text-muted-foreground/50" />
        <p className="mt-3 font-medium text-muted-foreground">No inventory yet</p>
        <p className="text-sm text-muted-foreground">
          Create locations and items using the form above
        </p>
      </div>
    );
  }

  return (
    <div className="rounded-lg border">
      <Table>
        <TableHeader className="bg-muted/50">
          {table.getHeaderGroups().map((headerGroup) => (
            <TableRow key={headerGroup.id}>
              {headerGroup.headers.map((header) => (
                <TableHead key={header.id} style={{ width: header.column.getSize() }}>
                  {header.isPlaceholder
                    ? null
                    : flexRender(header.column.columnDef.header, header.getContext())}
                </TableHead>
              ))}
            </TableRow>
          ))}
        </TableHeader>
        <TableBody>
          {table.getRowModel().rows.map((row) => {
            const isLocation = row.original.rowType === 'location';
            const isEditing = row.original.id === editingId;
            return (
              <TableRow
                key={row.id}
                onClick={() => onRowClick(row.original)}
                className={cn(
                  'cursor-pointer',
                  isLocation && 'bg-muted/30 font-medium',
                  !isLocation && 'pl-4',
                  isEditing && 'ring-2 ring-primary ring-inset'
                )}
              >
                {row.getVisibleCells().map((cell) => (
                  <TableCell key={cell.id}>
                    {flexRender(cell.column.columnDef.cell, cell.getContext())}
                  </TableCell>
                ))}
              </TableRow>
            );
          })}
        </TableBody>
      </Table>
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/inventory-table.tsx
git commit -m "feat(bulk-add): add inventory table with expandable rows"
```

---

## Task 3: Build Categories Table

**Files:**
- Create: `src/components/bulk-add/v2/categories-table.tsx`

**Step 1: Create the component**

```tsx
import { useState } from 'react';
import {
  useReactTable,
  getCoreRowModel,
  flexRender,
  type ColumnDef,
} from '@tanstack/react-table';
import { Button } from '@/components/ui/button';
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table';
import {
  Collapsible,
  CollapsibleContent,
  CollapsibleTrigger,
} from '@/components/ui/collapsible';
import { AssetDisplay } from '@/components/ui/asset-display';
import { Icon } from '@iconify/react';
import type { CategoryRow } from './types';
import { cn } from '@/lib/utils';

interface CategoriesTableProps {
  data: CategoryRow[];
  editingId?: string;
  onRowClick: (row: CategoryRow) => void;
  onDelete: (row: CategoryRow) => void;
}

const columns: ColumnDef<CategoryRow>[] = [
  {
    id: 'name',
    header: 'Name',
    cell: ({ row }) => {
      const { asset, assetType, name } = row.original;
      return (
        <div className="flex items-center gap-2">
          {asset && assetType && (
            <AssetDisplay asset={asset} type={assetType} size="sm" />
          )}
          <span>{name}</span>
        </div>
      );
    },
  },
  {
    id: 'definitions',
    header: 'Definitions',
    cell: ({ row }) => (
      <span className="text-sm text-muted-foreground">
        {row.original.definitionCount} definitions
      </span>
    ),
  },
  {
    id: 'types',
    header: 'Types',
    cell: ({ row }) => (
      <span className="text-sm text-muted-foreground">
        {row.original.definitionTypesSummary || '—'}
      </span>
    ),
  },
  {
    id: 'actions',
    header: () => null,
    cell: () => null, // Will be overridden with onDelete
    size: 40,
  },
];

export function CategoriesTable({
  data,
  editingId,
  onRowClick,
  onDelete,
}: CategoriesTableProps) {
  const [isOpen, setIsOpen] = useState(true);

  const columnsWithActions: ColumnDef<CategoryRow>[] = columns.map((col) =>
    col.id === 'actions'
      ? {
          ...col,
          cell: ({ row }) => (
            <Button
              variant="ghost"
              size="icon"
              className="size-7 text-muted-foreground hover:text-destructive"
              onClick={(e) => {
                e.stopPropagation();
                onDelete(row.original);
              }}
            >
              <Icon icon="lucide:trash-2" className="size-4" />
            </Button>
          ),
        }
      : col
  );

  const table = useReactTable({
    data,
    columns: columnsWithActions,
    getRowId: (row) => row.id,
    getCoreRowModel: getCoreRowModel(),
  });

  if (data.length === 0) {
    return null;
  }

  return (
    <Collapsible open={isOpen} onOpenChange={setIsOpen}>
      <CollapsibleTrigger asChild>
        <Button
          variant="ghost"
          className="flex w-full items-center justify-between px-3 py-2"
        >
          <div className="flex items-center gap-2">
            <Icon
              icon="lucide:chevron-right"
              className={cn(
                'size-4 transition-transform',
                isOpen && 'rotate-90'
              )}
            />
            <span className="font-medium">Categories ({data.length})</span>
          </div>
        </Button>
      </CollapsibleTrigger>
      <CollapsibleContent>
        <div className="rounded-lg border">
          <Table>
            <TableHeader className="bg-muted/50">
              {table.getHeaderGroups().map((headerGroup) => (
                <TableRow key={headerGroup.id}>
                  {headerGroup.headers.map((header) => (
                    <TableHead key={header.id}>
                      {header.isPlaceholder
                        ? null
                        : flexRender(header.column.columnDef.header, header.getContext())}
                    </TableHead>
                  ))}
                </TableRow>
              ))}
            </TableHeader>
            <TableBody>
              {table.getRowModel().rows.map((row) => {
                const isEditing = row.original.id === editingId;
                return (
                  <TableRow
                    key={row.id}
                    onClick={() => onRowClick(row.original)}
                    className={cn(
                      'cursor-pointer',
                      isEditing && 'ring-2 ring-primary ring-inset'
                    )}
                  >
                    {row.getVisibleCells().map((cell) => (
                      <TableCell key={cell.id}>
                        {flexRender(cell.column.columnDef.cell, cell.getContext())}
                      </TableCell>
                    ))}
                  </TableRow>
                );
              })}
            </TableBody>
          </Table>
        </div>
      </CollapsibleContent>
    </Collapsible>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/categories-table.tsx
git commit -m "feat(bulk-add): add collapsible categories table"
```

---

## Task 4: Build Inline Definition Builder

**Files:**
- Create: `src/components/bulk-add/v2/form-fields/inline-definition-builder.tsx`

**Step 1: Create the directory and component**

Adapt logic from `BulkMetadataDefinitions` but with props-based state management:

```tsx
import { useState } from 'react';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { ColoredBadge } from '@/components/ui/colored-badge';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { PresetColorPickerDropdown, PRESET_COLORS } from '@/components/ui/preset-color-picker';
import { Icon } from '@iconify/react';
import type { MetadataFieldType } from '@/types/metadata';
import type { BulkMetadataDefinition, BulkSelectOption } from '../../types';

interface InlineDefinitionBuilderProps {
  definitions: BulkMetadataDefinition[];
  onChange: (definitions: BulkMetadataDefinition[]) => void;
}

const METADATA_TYPES: Array<{ value: MetadataFieldType; label: string }> = [
  { value: 'string', label: 'Text' },
  { value: 'number', label: 'Number' },
  { value: 'boolean', label: 'Checkbox' },
  { value: 'date', label: 'Date' },
  { value: 'select', label: 'Select' },
  { value: 'multi_select', label: 'Multi-Select' },
  { value: 'user', label: 'User' },
  { value: 'json', label: 'JSON' },
];

const TYPE_COLORS: Record<MetadataFieldType, string> = {
  string: '#6B7280',
  number: '#3B82F6',
  boolean: '#10B981',
  date: '#F59E0B',
  select: '#8B5CF6',
  multi_select: '#A855F7',
  user: '#EC4899',
  json: '#0EA5E9',
};

let defIdCounter = 0;
let optIdCounter = 0;
const generateDefId = () => `def_${++defIdCounter}_${Date.now()}`;
const generateOptId = () => `opt_${++optIdCounter}_${Date.now()}`;

export function InlineDefinitionBuilder({
  definitions,
  onChange,
}: InlineDefinitionBuilderProps) {
  const [newDefKey, setNewDefKey] = useState('');
  const [newDefType, setNewDefType] = useState<MetadataFieldType>('string');

  const handleAddDefinition = () => {
    if (!newDefKey.trim()) return;

    const newDef: BulkMetadataDefinition = {
      tempId: generateDefId(),
      key: newDefKey.trim(),
      type: newDefType,
      options: [],
    };

    onChange([...definitions, newDef]);
    setNewDefKey('');
    setNewDefType('string');
  };

  const handleUpdateDefinition = (
    tempId: string,
    updates: Partial<BulkMetadataDefinition>
  ) => {
    onChange(
      definitions.map((def) =>
        def.tempId === tempId ? { ...def, ...updates } : def
      )
    );
  };

  const handleDeleteDefinition = (tempId: string) => {
    onChange(definitions.filter((def) => def.tempId !== tempId));
  };

  const handleAddOption = (defTempId: string, label: string, color: string) => {
    const definition = definitions.find((d) => d.tempId === defTempId);
    if (!definition) return;

    const newOption: BulkSelectOption = {
      tempId: generateOptId(),
      value: label.toLowerCase().replace(/\s+/g, '_'),
      label,
      color,
    };

    handleUpdateDefinition(defTempId, {
      options: [...definition.options, newOption],
    });
  };

  const handleDeleteOption = (defTempId: string, optionTempId: string) => {
    const definition = definitions.find((d) => d.tempId === defTempId);
    if (!definition) return;

    handleUpdateDefinition(defTempId, {
      options: definition.options.filter((opt) => opt.tempId !== optionTempId),
    });
  };

  return (
    <div className="space-y-3">
      <Label className="text-sm font-medium">Property Definitions</Label>

      {/* Add Definition Form */}
      <div className="flex gap-2">
        <Input
          placeholder="Property name"
          value={newDefKey}
          onChange={(e) => setNewDefKey(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter') {
              e.preventDefault();
              handleAddDefinition();
            }
          }}
          className="h-9 flex-1 text-sm"
        />
        <Select
          value={newDefType}
          onValueChange={(value: MetadataFieldType) => setNewDefType(value)}
        >
          <SelectTrigger className="h-9 w-[130px] text-sm">
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {METADATA_TYPES.map((type) => (
              <SelectItem key={type.value} value={type.value}>
                {type.label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <Button
          size="sm"
          className="h-9"
          onClick={handleAddDefinition}
          disabled={!newDefKey.trim()}
        >
          <Icon icon="lucide:plus" className="size-4" />
        </Button>
      </div>

      {/* Definition List */}
      {definitions.length === 0 ? (
        <div className="rounded-lg border border-dashed py-4 text-center">
          <p className="text-sm text-muted-foreground">
            No properties yet
          </p>
        </div>
      ) : (
        <div className="space-y-2">
          {definitions.map((definition) => (
            <DefinitionItem
              key={definition.tempId}
              definition={definition}
              onUpdate={(updates) =>
                handleUpdateDefinition(definition.tempId, updates)
              }
              onDelete={() => handleDeleteDefinition(definition.tempId)}
              onAddOption={(label, color) =>
                handleAddOption(definition.tempId, label, color)
              }
              onDeleteOption={(optionTempId) =>
                handleDeleteOption(definition.tempId, optionTempId)
              }
            />
          ))}
        </div>
      )}
    </div>
  );
}

interface DefinitionItemProps {
  definition: BulkMetadataDefinition;
  onUpdate: (updates: Partial<BulkMetadataDefinition>) => void;
  onDelete: () => void;
  onAddOption: (label: string, color: string) => void;
  onDeleteOption: (optionTempId: string) => void;
}

function DefinitionItem({
  definition,
  onUpdate,
  onDelete,
  onAddOption,
  onDeleteOption,
}: DefinitionItemProps) {
  const [optionLabel, setOptionLabel] = useState('');
  const [optionColor, setOptionColor] = useState<string>(PRESET_COLORS[0]);
  const [showOptions, setShowOptions] = useState(false);

  const color = TYPE_COLORS[definition.type];
  const typeLabel = METADATA_TYPES.find((t) => t.value === definition.type)?.label;
  const needsOptions = definition.type === 'select' || definition.type === 'multi_select';

  const handleAddOption = () => {
    if (!optionLabel.trim()) return;
    onAddOption(optionLabel.trim(), optionColor);
    setOptionLabel('');
    setOptionColor(PRESET_COLORS[0]);
  };

  return (
    <div className="space-y-2 rounded-lg border bg-background p-2">
      <div className="flex items-center gap-2">
        <Input
          value={definition.key}
          onChange={(e) => onUpdate({ key: e.target.value })}
          className="h-8 flex-1 text-sm font-medium"
        />
        <ColoredBadge color={color} className="shrink-0 text-xs">
          {typeLabel}
        </ColoredBadge>
        {needsOptions && (
          <Button
            variant="ghost"
            size="sm"
            onClick={() => setShowOptions(!showOptions)}
            className="h-7 text-xs"
          >
            {definition.options.length} options
          </Button>
        )}
        <Button
          variant="ghost"
          size="icon"
          className="size-7 text-destructive hover:text-destructive"
          onClick={onDelete}
        >
          <Icon icon="lucide:trash-2" className="size-3" />
        </Button>
      </div>

      {needsOptions && showOptions && (
        <div className="space-y-2 border-t pt-2">
          {definition.options.length > 0 && (
            <div className="flex flex-wrap gap-1">
              {definition.options.map((option) => (
                <ColoredBadge
                  key={option.tempId}
                  color={option.color}
                  className="text-xs"
                >
                  {option.label}
                  <button
                    type="button"
                    onClick={() => onDeleteOption(option.tempId)}
                    className="ml-1 hover:text-destructive"
                  >
                    ×
                  </button>
                </ColoredBadge>
              ))}
            </div>
          )}
          <div className="flex gap-2">
            <Input
              placeholder="Option label"
              value={optionLabel}
              onChange={(e) => setOptionLabel(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault();
                  handleAddOption();
                }
              }}
              className="h-7 flex-1 text-xs"
            />
            <PresetColorPickerDropdown
              value={optionColor}
              onChange={setOptionColor}
              columns={4}
              size="sm"
              triggerSize="sm"
            />
            <Button
              size="sm"
              onClick={handleAddOption}
              className="h-7 text-xs"
              disabled={!optionLabel.trim()}
            >
              <Icon icon="lucide:plus" className="size-3" />
            </Button>
          </div>
        </div>
      )}
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/form-fields/inline-definition-builder.tsx
git commit -m "feat(bulk-add): add inline definition builder for category form"
```

---

## Task 5: Build Location Form

**Files:**
- Create: `src/components/bulk-add/v2/form-fields/location-form.tsx`

**Step 1: Create the component**

```tsx
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { BulkAssetPicker } from '../../bulk-asset-picker';
import type { LocationFormData, SubFormProps } from '../types';
import type { Asset } from '@/types/base-entity';

type LocationFormProps = SubFormProps<LocationFormData>;

export function LocationForm({ data, onChange }: LocationFormProps) {
  const handleAssetChange = (asset: string, assetType: Asset) => {
    onChange({ asset, assetType });
  };

  return (
    <div className="space-y-4">
      <div className="flex items-start gap-3">
        <BulkAssetPicker
          asset={data.asset}
          assetType={data.assetType}
          onAssetChange={handleAssetChange}
        />
        <div className="flex-1 space-y-1">
          <Label htmlFor="location-name" className="text-sm">
            Location Name
          </Label>
          <Input
            id="location-name"
            value={data.name}
            onChange={(e) => onChange({ name: e.target.value })}
            placeholder="e.g., Garage, Kitchen Pantry"
            autoFocus
          />
        </div>
      </div>

      <div className="space-y-1">
        <Label htmlFor="location-description" className="text-sm text-muted-foreground">
          Description (optional)
        </Label>
        <Textarea
          id="location-description"
          value={data.description ?? ''}
          onChange={(e) => onChange({ description: e.target.value })}
          placeholder="Add a description..."
          rows={2}
          className="resize-none"
        />
      </div>
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/form-fields/location-form.tsx
git commit -m "feat(bulk-add): add location form component"
```

---

## Task 6: Build Category Form

**Files:**
- Create: `src/components/bulk-add/v2/form-fields/category-form.tsx`

**Step 1: Create the component**

```tsx
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { BulkAssetPicker } from '../../bulk-asset-picker';
import { InlineDefinitionBuilder } from './inline-definition-builder';
import type { CategoryFormData, SubFormProps } from '../types';
import type { Asset } from '@/types/base-entity';

type CategoryFormProps = SubFormProps<CategoryFormData>;

export function CategoryForm({ data, onChange }: CategoryFormProps) {
  const handleAssetChange = (asset: string, assetType: Asset) => {
    onChange({ asset, assetType });
  };

  return (
    <div className="space-y-4">
      <div className="flex items-start gap-3">
        <BulkAssetPicker
          asset={data.asset}
          assetType={data.assetType}
          onAssetChange={handleAssetChange}
        />
        <div className="flex-1 space-y-1">
          <Label htmlFor="category-name" className="text-sm">
            Category Name
          </Label>
          <Input
            id="category-name"
            value={data.name}
            onChange={(e) => onChange({ name: e.target.value })}
            placeholder="e.g., Electronics, Tools, Clothing"
            autoFocus
          />
        </div>
      </div>

      <div className="space-y-1">
        <Label htmlFor="category-description" className="text-sm text-muted-foreground">
          Description (optional)
        </Label>
        <Textarea
          id="category-description"
          value={data.description ?? ''}
          onChange={(e) => onChange({ description: e.target.value })}
          placeholder="Add a description..."
          rows={2}
          className="resize-none"
        />
      </div>

      <InlineDefinitionBuilder
        definitions={data.definitions}
        onChange={(definitions) => onChange({ definitions })}
      />
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/form-fields/category-form.tsx
git commit -m "feat(bulk-add): add category form component"
```

---

## Task 7: Build Item Form

**Files:**
- Create: `src/components/bulk-add/v2/form-fields/item-form.tsx`

**Step 1: Create the component**

This is the most complex form. It needs:
- Location selector (pending + existing locations)
- Category selector (pending + existing categories)
- Property inputs when category is selected
- Quantity and condition fields

```tsx
import { useMemo } from 'react';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { BulkAssetPicker } from '../../bulk-asset-picker';
import { BulkItemPropertiesInput } from '../../shared/bulk-item-properties-input';
import {
  adaptMetadataDefinitions,
  adaptPendingDefinitions,
} from '../../shared/metadata-adapter';
import { CONDITION_OPTIONS } from '@/lib/condition';
import { useMetadataDefinitions } from '@/hooks/metadata';
import type { ItemFormData, SubFormProps } from '../types';
import type { Asset } from '@/types/base-entity';
import type { BulkLocation, BulkCategory } from '../../types';
import type { Location } from '@/data/locations';
import type { Category } from '@/data/categories';
import type { BulkAddItem } from '../../shared/types';

interface ItemFormProps extends SubFormProps<ItemFormData> {
  /** Pending locations from bulk add state */
  pendingLocations: BulkLocation[];
  /** Existing workspace locations */
  existingLocations: Location[];
  /** Pending categories from bulk add state */
  pendingCategories: BulkCategory[];
  /** Existing workspace categories */
  existingCategories: Category[];
}

export function ItemForm({
  data,
  onChange,
  pendingLocations,
  existingLocations,
  pendingCategories,
  existingCategories,
}: ItemFormProps) {
  // Fetch definitions for selected existing category
  const { data: existingDefinitions } = useMetadataDefinitions(
    data.categoryId ?? null
  );

  // Get definitions for the selected category (pending or existing)
  const definitions = useMemo(() => {
    if (data.categoryTempId) {
      const pending = pendingCategories.find(
        (c) => c.tempId === data.categoryTempId
      );
      return pending ? adaptPendingDefinitions(pending.definitions) : [];
    }
    if (data.categoryId && existingDefinitions) {
      return adaptMetadataDefinitions(existingDefinitions);
    }
    return [];
  }, [data.categoryId, data.categoryTempId, pendingCategories, existingDefinitions]);

  const handleAssetChange = (asset: string, assetType: Asset) => {
    onChange({ asset, assetType });
  };

  const handleLocationChange = (value: string) => {
    // Check if it's a pending location
    const isPending = pendingLocations.some((loc) => loc.tempId === value);
    onChange({
      locationRef: value,
      isLocationPending: isPending,
    });
  };

  const handleCategoryChange = (value: string) => {
    if (value === 'none') {
      onChange({ categoryId: undefined, categoryTempId: undefined, metadata: {} });
      return;
    }
    // Check if it's a pending category
    const isPending = pendingCategories.some((cat) => cat.tempId === value);
    if (isPending) {
      onChange({ categoryId: undefined, categoryTempId: value, metadata: {} });
    } else {
      onChange({ categoryId: value, categoryTempId: undefined, metadata: {} });
    }
  };

  // Convert ItemFormData to BulkAddItem shape for BulkItemPropertiesInput
  const bulkAddItem: BulkAddItem = useMemo(
    () => ({
      tempId: 'form-item',
      name: data.name,
      asset: data.asset,
      assetType: data.assetType,
      categoryId: data.categoryId,
      categoryTempId: data.categoryTempId,
      quantity: data.quantity,
      condition: data.condition,
      metadata: Object.entries(data.metadata).map(([key, value]) => {
        // Key could be a tempId (for pending) or real ID (for existing)
        const isPending = pendingCategories.some((c) =>
          c.definitions.some((d) => d.tempId === key)
        );
        return isPending
          ? { definitionTempId: key, value }
          : { definitionId: key, value };
      }),
      expanded: true,
    }),
    [data, pendingCategories]
  );

  const handleItemChange = (updates: Partial<BulkAddItem>) => {
    if (updates.metadata) {
      const newMetadata: Record<string, unknown> = {};
      for (const mv of updates.metadata) {
        const key = mv.definitionTempId ?? mv.definitionId;
        if (key) {
          newMetadata[key] = mv.value;
        }
      }
      onChange({ metadata: newMetadata });
    }
  };

  const selectedLocationValue = data.locationRef || '';
  const selectedCategoryValue = data.categoryTempId || data.categoryId || 'none';

  return (
    <div className="space-y-4">
      <div className="flex items-start gap-3">
        <BulkAssetPicker
          asset={data.asset}
          assetType={data.assetType}
          onAssetChange={handleAssetChange}
        />
        <div className="flex-1 space-y-1">
          <Label htmlFor="item-name" className="text-sm">
            Item Name
          </Label>
          <Input
            id="item-name"
            value={data.name}
            onChange={(e) => onChange({ name: e.target.value })}
            placeholder="e.g., Power Drill, Winter Jacket"
            autoFocus
          />
        </div>
      </div>

      <div className="grid grid-cols-2 gap-4">
        {/* Location Selector */}
        <div className="space-y-1">
          <Label className="text-sm">
            Location <span className="text-destructive">*</span>
          </Label>
          <Select value={selectedLocationValue} onValueChange={handleLocationChange}>
            <SelectTrigger>
              <SelectValue placeholder="Select location" />
            </SelectTrigger>
            <SelectContent>
              {pendingLocations.length > 0 && (
                <>
                  <div className="px-2 py-1.5 text-xs font-medium text-muted-foreground">
                    New Locations
                  </div>
                  {pendingLocations.map((loc) => (
                    <SelectItem key={loc.tempId} value={loc.tempId}>
                      {loc.name}
                    </SelectItem>
                  ))}
                </>
              )}
              {existingLocations.length > 0 && (
                <>
                  <div className="px-2 py-1.5 text-xs font-medium text-muted-foreground">
                    Existing Locations
                  </div>
                  {existingLocations.map((loc) => (
                    <SelectItem key={loc.id} value={loc.id}>
                      {loc.name}
                    </SelectItem>
                  ))}
                </>
              )}
            </SelectContent>
          </Select>
        </div>

        {/* Category Selector */}
        <div className="space-y-1">
          <Label className="text-sm">Category</Label>
          <Select value={selectedCategoryValue} onValueChange={handleCategoryChange}>
            <SelectTrigger>
              <SelectValue placeholder="Select category (optional)" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="none">No category</SelectItem>
              {pendingCategories.length > 0 && (
                <>
                  <div className="px-2 py-1.5 text-xs font-medium text-muted-foreground">
                    New Categories
                  </div>
                  {pendingCategories.map((cat) => (
                    <SelectItem key={cat.tempId} value={cat.tempId}>
                      {cat.name}
                    </SelectItem>
                  ))}
                </>
              )}
              {existingCategories.length > 0 && (
                <>
                  <div className="px-2 py-1.5 text-xs font-medium text-muted-foreground">
                    Existing Categories
                  </div>
                  {existingCategories.map((cat) => (
                    <SelectItem key={cat.id} value={cat.id}>
                      {cat.name}
                    </SelectItem>
                  ))}
                </>
              )}
            </SelectContent>
          </Select>
        </div>
      </div>

      {/* Property Fields (when category selected) */}
      {definitions.length > 0 && (
        <div className="rounded-lg border bg-muted/30 p-3">
          <BulkItemPropertiesInput
            item={bulkAddItem}
            definitions={definitions}
            onItemChange={handleItemChange}
          />
        </div>
      )}

      {/* Quantity and Condition */}
      <div className="grid grid-cols-2 gap-4">
        <div className="space-y-1">
          <Label htmlFor="item-quantity" className="text-sm">
            Quantity
          </Label>
          <Input
            id="item-quantity"
            type="number"
            min={1}
            value={data.quantity}
            onChange={(e) => onChange({ quantity: parseInt(e.target.value, 10) || 1 })}
          />
        </div>
        <div className="space-y-1">
          <Label className="text-sm">Condition</Label>
          <Select
            value={data.condition || 'none'}
            onValueChange={(v) =>
              onChange({ condition: v === 'none' ? undefined : (v as ItemFormData['condition']) })
            }
          >
            <SelectTrigger>
              <SelectValue placeholder="Select condition" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="none">Not specified</SelectItem>
              {CONDITION_OPTIONS.map((opt) => (
                <SelectItem key={opt.value} value={opt.value}>
                  {opt.label}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
      </div>

      {/* Description */}
      <div className="space-y-1">
        <Label htmlFor="item-description" className="text-sm text-muted-foreground">
          Description (optional)
        </Label>
        <Textarea
          id="item-description"
          value={data.description ?? ''}
          onChange={(e) => onChange({ description: e.target.value })}
          placeholder="Add a description..."
          rows={2}
          className="resize-none"
        />
      </div>
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/form-fields/item-form.tsx
git commit -m "feat(bulk-add): add item form with location/category selection and properties"
```

---

## Task 8: Build Main Form Component

**Files:**
- Create: `src/components/bulk-add/v2/bulk-add-form.tsx`

**Step 1: Create the component**

```tsx
import { useState, useEffect, useCallback } from 'react';
import { Button } from '@/components/ui/button';
import { ToggleGroup, ToggleGroupItem } from '@/components/ui/toggle-group';
import { Icon } from '@iconify/react';
import { LocationForm } from './form-fields/location-form';
import { ItemForm } from './form-fields/item-form';
import { CategoryForm } from './form-fields/category-form';
import type {
  BulkEntityType,
  EditTarget,
  LocationFormData,
  ItemFormData,
  CategoryFormData,
} from './types';
import type { BulkLocation, BulkCategory, BulkItem } from '../types';
import type { Location } from '@/data/locations';
import type { Category } from '@/data/categories';

interface BulkAddFormProps {
  /** Current entity type being created/edited */
  activeEntityType: BulkEntityType;
  onEntityTypeChange: (type: BulkEntityType) => void;
  /** Entity being edited, or null for create mode */
  editTarget: EditTarget | null;
  /** Pending locations from bulk add state */
  pendingLocations: BulkLocation[];
  /** Existing workspace locations */
  existingLocations: Location[];
  /** Pending categories from bulk add state */
  pendingCategories: BulkCategory[];
  /** Existing workspace categories */
  existingCategories: Category[];
  /** Callback when creating a new entity */
  onCreate: (
    type: BulkEntityType,
    data: LocationFormData | ItemFormData | CategoryFormData
  ) => void;
  /** Callback when updating an existing entity */
  onUpdate: (
    target: EditTarget,
    data: LocationFormData | ItemFormData | CategoryFormData
  ) => void;
  /** Callback when canceling edit mode */
  onCancelEdit: () => void;
  /** Callback when form dirty state changes */
  onDirtyChange: (isDirty: boolean) => void;
}

const EMPTY_LOCATION: LocationFormData = { name: '' };
const EMPTY_ITEM: ItemFormData = {
  name: '',
  locationRef: '',
  isLocationPending: false,
  quantity: 1,
  metadata: {},
};
const EMPTY_CATEGORY: CategoryFormData = { name: '', definitions: [] };

export function BulkAddForm({
  activeEntityType,
  onEntityTypeChange,
  editTarget,
  pendingLocations,
  existingLocations,
  pendingCategories,
  existingCategories,
  onCreate,
  onUpdate,
  onCancelEdit,
  onDirtyChange,
}: BulkAddFormProps) {
  const [locationData, setLocationData] = useState<LocationFormData>(EMPTY_LOCATION);
  const [itemData, setItemData] = useState<ItemFormData>(EMPTY_ITEM);
  const [categoryData, setCategoryData] = useState<CategoryFormData>(EMPTY_CATEGORY);
  const [initialData, setInitialData] = useState<string>('');

  const isEditing = editTarget !== null;

  // Get current form data based on entity type
  const getCurrentData = useCallback(() => {
    switch (activeEntityType) {
      case 'location':
        return locationData;
      case 'item':
        return itemData;
      case 'category':
        return categoryData;
    }
  }, [activeEntityType, locationData, itemData, categoryData]);

  // Check if form is dirty
  useEffect(() => {
    const currentData = JSON.stringify(getCurrentData());
    const isDirty = currentData !== initialData;
    onDirtyChange(isDirty);
  }, [getCurrentData, initialData, onDirtyChange]);

  // Populate form when editTarget changes
  useEffect(() => {
    if (!editTarget) {
      // Clear form for create mode
      setLocationData(EMPTY_LOCATION);
      setItemData(EMPTY_ITEM);
      setCategoryData(EMPTY_CATEGORY);
      setInitialData(JSON.stringify(
        activeEntityType === 'location' ? EMPTY_LOCATION :
        activeEntityType === 'item' ? EMPTY_ITEM : EMPTY_CATEGORY
      ));
      return;
    }

    // Populate form with entity data
    if (editTarget.entityType === 'location') {
      const location = pendingLocations.find((l) => l.tempId === editTarget.tempId);
      if (location) {
        const data: LocationFormData = {
          name: location.name,
          asset: location.asset,
          assetType: location.assetType,
          description: location.description,
        };
        setLocationData(data);
        setInitialData(JSON.stringify(data));
      }
    } else if (editTarget.entityType === 'item') {
      const location = pendingLocations.find((l) => l.tempId === editTarget.locationTempId);
      const item = location?.items.find((i) => i.tempId === editTarget.tempId);
      if (item && location) {
        const data: ItemFormData = {
          name: item.name,
          asset: item.asset,
          assetType: item.assetType,
          description: item.description,
          locationRef: location.tempId,
          isLocationPending: true,
          categoryId: item.categoryId,
          categoryTempId: item.categoryTempId,
          quantity: item.quantity ?? 1,
          condition: item.condition,
          metadata: item.metadata.reduce(
            (acc, mv) => {
              const key = mv.definitionTempId;
              if (key) acc[key] = mv.value;
              return acc;
            },
            {} as Record<string, unknown>
          ),
        };
        setItemData(data);
        setInitialData(JSON.stringify(data));
      }
    } else if (editTarget.entityType === 'category') {
      const category = pendingCategories.find((c) => c.tempId === editTarget.tempId);
      if (category) {
        const data: CategoryFormData = {
          name: category.name,
          asset: category.asset,
          assetType: category.assetType,
          description: category.description,
          definitions: category.definitions,
        };
        setCategoryData(data);
        setInitialData(JSON.stringify(data));
      }
    }
  }, [editTarget, pendingLocations, pendingCategories, activeEntityType]);

  const handleSubmit = () => {
    const data = getCurrentData();

    // Validate required fields
    if (!data.name.trim()) return;
    if (activeEntityType === 'item' && !(data as ItemFormData).locationRef) return;

    if (isEditing && editTarget) {
      onUpdate(editTarget, data);
    } else {
      onCreate(activeEntityType, data);
    }

    // Reset form after submit
    switch (activeEntityType) {
      case 'location':
        setLocationData(EMPTY_LOCATION);
        break;
      case 'item':
        setItemData(EMPTY_ITEM);
        break;
      case 'category':
        setCategoryData(EMPTY_CATEGORY);
        break;
    }
    setInitialData(JSON.stringify(
      activeEntityType === 'location' ? EMPTY_LOCATION :
      activeEntityType === 'item' ? EMPTY_ITEM : EMPTY_CATEGORY
    ));
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'Enter' && !e.shiftKey && e.target instanceof HTMLInputElement) {
      e.preventDefault();
      handleSubmit();
    }
    if (e.key === 'Escape' && isEditing) {
      e.preventDefault();
      onCancelEdit();
    }
  };

  const canSubmit = () => {
    const data = getCurrentData();
    if (!data.name.trim()) return false;
    if (activeEntityType === 'item' && !(data as ItemFormData).locationRef) return false;
    return true;
  };

  return (
    <div
      className="rounded-lg border bg-card p-4 space-y-4"
      onKeyDown={handleKeyDown}
    >
      {/* Entity Type Toggle */}
      <div className="flex items-center justify-between">
        <ToggleGroup
          type="single"
          value={activeEntityType}
          onValueChange={(v) => v && onEntityTypeChange(v as BulkEntityType)}
          className="justify-start"
        >
          <ToggleGroupItem value="location" className="gap-1.5">
            <Icon icon="lucide:map-pin" className="size-4" />
            Location
          </ToggleGroupItem>
          <ToggleGroupItem value="item" className="gap-1.5">
            <Icon icon="lucide:package" className="size-4" />
            Item
          </ToggleGroupItem>
          <ToggleGroupItem value="category" className="gap-1.5">
            <Icon icon="lucide:tag" className="size-4" />
            Category
          </ToggleGroupItem>
        </ToggleGroup>
      </div>

      {/* Dynamic Form */}
      {activeEntityType === 'location' && (
        <LocationForm
          data={locationData}
          onChange={(updates) => setLocationData((prev) => ({ ...prev, ...updates }))}
          isEditing={isEditing}
        />
      )}
      {activeEntityType === 'item' && (
        <ItemForm
          data={itemData}
          onChange={(updates) => setItemData((prev) => ({ ...prev, ...updates }))}
          isEditing={isEditing}
          pendingLocations={pendingLocations}
          existingLocations={existingLocations}
          pendingCategories={pendingCategories}
          existingCategories={existingCategories}
        />
      )}
      {activeEntityType === 'category' && (
        <CategoryForm
          data={categoryData}
          onChange={(updates) => setCategoryData((prev) => ({ ...prev, ...updates }))}
          isEditing={isEditing}
        />
      )}

      {/* Actions */}
      <div className="flex items-center justify-end gap-2">
        {isEditing && (
          <Button variant="outline" onClick={onCancelEdit}>
            Cancel
          </Button>
        )}
        <Button onClick={handleSubmit} disabled={!canSubmit()}>
          {isEditing ? 'Update' : 'Create'}
        </Button>
      </div>
    </div>
  );
}
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/bulk-add-form.tsx
git commit -m "feat(bulk-add): add main form component with entity type switching"
```

---

## Task 9: Create Index Barrel Export

**Files:**
- Create: `src/components/bulk-add/v2/index.ts`

**Step 1: Create barrel export**

```typescript
export { BulkAddForm } from './bulk-add-form';
export { InventoryTable } from './inventory-table';
export { CategoriesTable } from './categories-table';
export * from './types';
```

**Step 2: Commit**

```bash
git add src/components/bulk-add/v2/index.ts
git commit -m "feat(bulk-add): add v2 barrel export"
```

---

## Task 10: Integrate Into add.tsx

**Files:**
- Modify: `src/routes/_app/_layout/add.tsx`

This is the largest integration task. Replace the two-column layout with the new component tree.

**Step 1: Add imports**

Add at top of file:

```typescript
import { useState, useMemo, useCallback } from 'react';
import {
  BulkAddForm,
  InventoryTable,
  CategoriesTable,
  type BulkEntityType,
  type EditTarget,
  type InventoryRow,
  type CategoryRow,
  type LocationFormData,
  type ItemFormData,
  type CategoryFormData,
} from '@/components/bulk-add/v2';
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
import { useLocations } from '@/data/locations';
import { useCategories } from '@/data/categories';
```

**Step 2: Add new state variables**

Inside the component, add after existing state:

```typescript
// New v2 state
const [activeEntityType, setActiveEntityType] = useState<BulkEntityType>('location');
const [editTarget, setEditTarget] = useState<EditTarget | null>(null);
const [formDirty, setFormDirty] = useState(false);
const [pendingRowClick, setPendingRowClick] = useState<InventoryRow | CategoryRow | null>(null);

// Fetch existing entities
const { data: existingLocations = [] } = useLocations();
const { data: existingCategories = [] } = useCategories();
```

**Step 3: Add derived data (useMemo)**

```typescript
// Transform locations to InventoryRows
const inventoryRows = useMemo<InventoryRow[]>(() => {
  return locations.map((loc) => ({
    id: loc.tempId,
    rowType: 'location' as const,
    name: loc.isExisting ? loc.existingLocationName! : loc.name,
    asset: loc.isExisting ? loc.existingLocationAsset : loc.asset,
    assetType: loc.assetType,
    isExisting: loc.isExisting,
    filledProperties: 0,
    totalProperties: 0,
    subRows: loc.items.map((item) => {
      // Find category name
      let categoryName: string | undefined;
      if (item.categoryId) {
        categoryName = existingCategories.find((c) => c.id === item.categoryId)?.name;
      } else if (item.categoryTempId) {
        categoryName = categories.find((c) => c.tempId === item.categoryTempId)?.name;
      }

      // Count filled properties
      const filledProperties = item.metadata.filter((m) => m.value != null && m.value !== '').length;

      // Count total properties from category
      let totalProperties = 0;
      if (item.categoryId) {
        // Would need to fetch, for now estimate from metadata length
        totalProperties = item.metadata.length;
      } else if (item.categoryTempId) {
        const cat = categories.find((c) => c.tempId === item.categoryTempId);
        totalProperties = cat?.definitions.length ?? 0;
      }

      return {
        id: item.tempId,
        rowType: 'item' as const,
        name: item.name,
        asset: item.asset,
        assetType: item.assetType,
        categoryName,
        filledProperties,
        totalProperties,
        locationTempId: loc.tempId,
      };
    }),
  }));
}, [locations, categories, existingCategories]);

// Transform categories to CategoryRows
const categoryRows = useMemo<CategoryRow[]>(() => {
  return categories.map((cat) => {
    const typeSet = new Set(cat.definitions.map((d) => {
      const typeLabels: Record<string, string> = {
        string: 'Text',
        number: 'Number',
        boolean: 'Checkbox',
        date: 'Date',
        select: 'Select',
        multi_select: 'Multi-Select',
        user: 'User',
        json: 'JSON',
      };
      return typeLabels[d.type] || d.type;
    }));

    return {
      id: cat.tempId,
      name: cat.name,
      asset: cat.asset,
      assetType: cat.assetType,
      definitionCount: cat.definitions.length,
      definitionTypesSummary: Array.from(typeSet).join(', '),
    };
  });
}, [categories]);
```

**Step 4: Add handlers**

```typescript
// Handle row click with dirty check
const handleRowClick = useCallback(
  (row: InventoryRow | CategoryRow) => {
    if (formDirty) {
      setPendingRowClick(row);
      return;
    }
    
    if ('rowType' in row) {
      // InventoryRow
      if (row.rowType === 'location') {
        setActiveEntityType('location');
        setEditTarget({ entityType: 'location', tempId: row.id });
      } else {
        setActiveEntityType('item');
        setEditTarget({
          entityType: 'item',
          tempId: row.id,
          locationTempId: row.locationTempId,
        });
      }
    } else {
      // CategoryRow
      setActiveEntityType('category');
      setEditTarget({ entityType: 'category', tempId: row.id });
    }
  },
  [formDirty]
);

const handleConfirmRowClick = () => {
  if (pendingRowClick) {
    setFormDirty(false);
    handleRowClick(pendingRowClick);
    setPendingRowClick(null);
  }
};

const handleCancelRowClick = () => {
  setPendingRowClick(null);
};

// Create handlers
const handleCreate = useCallback(
  (type: BulkEntityType, data: LocationFormData | ItemFormData | CategoryFormData) => {
    if (type === 'location') {
      const locData = data as LocationFormData;
      const newLoc: BulkLocation = {
        tempId: generateTempId(),
        name: locData.name,
        asset: locData.asset,
        assetType: locData.assetType,
        description: locData.description,
        items: [],
        expanded: true,
      };
      setLocations((prev) => [...prev, newLoc]);
    } else if (type === 'item') {
      const itemData = data as ItemFormData;
      const newItem: BulkItem = {
        tempId: generateTempId(),
        name: itemData.name,
        asset: itemData.asset,
        assetType: itemData.assetType,
        description: itemData.description,
        categoryId: itemData.categoryId,
        categoryTempId: itemData.categoryTempId,
        quantity: itemData.quantity,
        condition: itemData.condition,
        metadata: Object.entries(itemData.metadata).map(([key, value]) => ({
          definitionTempId: key,
          value: value as BulkMetadataValue['value'],
        })),
      };

      // Add item to the correct location
      if (itemData.isLocationPending) {
        setLocations((prev) =>
          prev.map((loc) =>
            loc.tempId === itemData.locationRef
              ? { ...loc, items: [...loc.items, newItem] }
              : loc
          )
        );
      } else {
        // Create a location entry for existing location if not already present
        setLocations((prev) => {
          const existing = prev.find(
            (loc) => loc.isExisting && loc.existingLocationId === itemData.locationRef
          );
          if (existing) {
            return prev.map((loc) =>
              loc === existing
                ? { ...loc, items: [...loc.items, newItem] }
                : loc
            );
          }
          const existingLoc = existingLocations.find((l) => l.id === itemData.locationRef);
          return [
            ...prev,
            {
              tempId: generateTempId(),
              name: '',
              items: [newItem],
              expanded: true,
              isExisting: true,
              existingLocationId: itemData.locationRef,
              existingLocationName: existingLoc?.name,
              existingLocationAsset: existingLoc?.asset,
            },
          ];
        });
      }
    } else if (type === 'category') {
      const catData = data as CategoryFormData;
      const newCat: BulkCategory = {
        tempId: generateTempId(),
        name: catData.name,
        asset: catData.asset,
        assetType: catData.assetType,
        description: catData.description,
        definitions: catData.definitions,
        expanded: true,
      };
      setCategories((prev) => [...prev, newCat]);
    }
  },
  [existingLocations]
);

// Update handlers
const handleUpdate = useCallback(
  (target: EditTarget, data: LocationFormData | ItemFormData | CategoryFormData) => {
    if (target.entityType === 'location') {
      const locData = data as LocationFormData;
      setLocations((prev) =>
        prev.map((loc) =>
          loc.tempId === target.tempId
            ? {
                ...loc,
                name: locData.name,
                asset: locData.asset,
                assetType: locData.assetType,
                description: locData.description,
              }
            : loc
        )
      );
    } else if (target.entityType === 'item') {
      const itemData = data as ItemFormData;
      setLocations((prev) =>
        prev.map((loc) =>
          loc.tempId === target.locationTempId
            ? {
                ...loc,
                items: loc.items.map((item) =>
                  item.tempId === target.tempId
                    ? {
                        ...item,
                        name: itemData.name,
                        asset: itemData.asset,
                        assetType: itemData.assetType,
                        description: itemData.description,
                        categoryId: itemData.categoryId,
                        categoryTempId: itemData.categoryTempId,
                        quantity: itemData.quantity,
                        condition: itemData.condition,
                        metadata: Object.entries(itemData.metadata).map(([key, value]) => ({
                          definitionTempId: key,
                          value: value as BulkMetadataValue['value'],
                        })),
                      }
                    : item
                ),
              }
            : loc
        )
      );
    } else if (target.entityType === 'category') {
      const catData = data as CategoryFormData;
      setCategories((prev) =>
        prev.map((cat) =>
          cat.tempId === target.tempId
            ? {
                ...cat,
                name: catData.name,
                asset: catData.asset,
                assetType: catData.assetType,
                description: catData.description,
                definitions: catData.definitions,
              }
            : cat
        )
      );
    }
    setEditTarget(null);
  },
  []
);

// Delete handlers
const handleDeleteInventoryRow = useCallback((row: InventoryRow) => {
  if (row.rowType === 'location') {
    setLocations((prev) => prev.filter((loc) => loc.tempId !== row.id));
  } else {
    setLocations((prev) =>
      prev.map((loc) =>
        loc.tempId === row.locationTempId
          ? { ...loc, items: loc.items.filter((item) => item.tempId !== row.id) }
          : loc
      )
    );
  }
  // Clear edit target if deleting the entity being edited
  if (editTarget?.tempId === row.id) {
    setEditTarget(null);
  }
}, [editTarget]);

const handleDeleteCategoryRow = useCallback((row: CategoryRow) => {
  // Clear category references from items
  setLocations((prev) =>
    prev.map((loc) => ({
      ...loc,
      items: loc.items.map((item) =>
        item.categoryTempId === row.id
          ? { ...item, categoryTempId: undefined, metadata: [] }
          : item
      ),
    }))
  );
  setCategories((prev) => prev.filter((cat) => cat.tempId !== row.id));
  if (editTarget?.tempId === row.id) {
    setEditTarget(null);
  }
}, [editTarget]);

const handleCancelEdit = useCallback(() => {
  setEditTarget(null);
}, []);
```

**Step 5: Replace JSX**

Replace the body of the component's return statement (keep the page container and header):

```tsx
return (
  <div className="container max-w-4xl space-y-6 py-6">
    {/* Header */}
    <div className="flex items-center justify-between">
      <h1 className="text-2xl font-bold">Bulk Add Inventory</h1>
      <div className="flex gap-2">
        <Button
          variant="outline"
          onClick={handleClearAll}
          disabled={locations.length === 0 && categories.length === 0}
        >
          Clear All
        </Button>
        <Button
          onClick={handleSubmit}
          disabled={isSubmitting || (locations.length === 0 && categories.length === 0)}
        >
          {isSubmitting ? 'Saving...' : 'Save All'}
        </Button>
      </div>
    </div>

    {/* Creation Form */}
    <BulkAddForm
      activeEntityType={activeEntityType}
      onEntityTypeChange={setActiveEntityType}
      editTarget={editTarget}
      pendingLocations={locations}
      existingLocations={existingLocations}
      pendingCategories={categories}
      existingCategories={existingCategories}
      onCreate={handleCreate}
      onUpdate={handleUpdate}
      onCancelEdit={handleCancelEdit}
      onDirtyChange={setFormDirty}
    />

    {/* Inventory Table */}
    <InventoryTable
      data={inventoryRows}
      editingId={editTarget?.tempId}
      onRowClick={handleRowClick}
      onDelete={handleDeleteInventoryRow}
    />

    {/* Categories Table */}
    <CategoriesTable
      data={categoryRows}
      editingId={editTarget?.entityType === 'category' ? editTarget.tempId : undefined}
      onRowClick={handleRowClick}
      onDelete={handleDeleteCategoryRow}
    />

    {/* Dirty Form Confirmation Dialog */}
    <AlertDialog open={pendingRowClick !== null} onOpenChange={() => setPendingRowClick(null)}>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Unsaved Changes</AlertDialogTitle>
          <AlertDialogDescription>
            You have unsaved changes in the form. Do you want to discard them and edit
            the selected item?
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel onClick={handleCancelRowClick}>Cancel</AlertDialogCancel>
          <AlertDialogAction onClick={handleConfirmRowClick}>
            Discard Changes
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  </div>
);
```

**Step 6: Verify build**

```bash
cd itemize-web && pnpm build
```

Expected: Build succeeds with no type errors.

**Step 7: Commit**

```bash
git add src/routes/_app/_layout/add.tsx
git commit -m "feat(bulk-add): integrate v2 components into add page"
```

---

## Task 11: Update handleSubmit for New Fields

**Files:**
- Modify: `src/routes/_app/_layout/add.tsx`

Update the `handleSubmit` function to pass `quantity`, `condition`, and `description` fields.

**Step 1: Update item creation**

Find the item creation call in `handleSubmit` and add the new fields:

```typescript
// In the items loop, update the createItemMutation call:
const newItem = await createItemMutation.mutateAsync({
  input: {
    name: item.name,
    description: item.description,  // ADD
    asset: item.asset,
    assetType: item.assetType,
    locationId: resolvedLocationId,
    categoryId: resolvedCategoryId,
    quantity: item.quantity ?? 1,   // ADD
    condition: item.condition,       // ADD
  },
});
```

**Step 2: Update location creation**

```typescript
// In the locations loop:
const newLocation = await createLocationMutation.mutateAsync({
  input: {
    name: loc.name,
    description: loc.description,  // ADD
    asset: loc.asset,
    assetType: loc.assetType,
  },
});
```

**Step 3: Update category creation**

```typescript
// In the categories loop:
const newCategory = await createCategoryMutation.mutateAsync({
  input: {
    name: cat.name,
    description: cat.description,  // ADD
    asset: cat.asset,
    assetType: cat.assetType,
  },
});
```

**Step 4: Verify build**

```bash
cd itemize-web && pnpm build
```

**Step 5: Commit**

```bash
git add src/routes/_app/_layout/add.tsx
git commit -m "feat(bulk-add): pass quantity, condition, description to mutations"
```

---

## Task 12: Polish - Keyboard Navigation and Empty States

**Files:**
- Modify: `src/components/bulk-add/v2/bulk-add-form.tsx`
- Modify: `src/components/bulk-add/v2/inventory-table.tsx`

**Step 1: Add focus management in bulk-add-form.tsx**

When form resets after create/update, re-focus the name input. Add a ref:

```tsx
import { useRef } from 'react';

// In component:
const nameInputRef = useRef<HTMLInputElement>(null);

// After handleSubmit resets form:
setTimeout(() => nameInputRef.current?.focus(), 0);

// Pass ref to sub-forms via a new prop, e.g. in LocationForm:
<Input ref={nameInputRef} ... />
```

**Step 2: Update form components to accept inputRef**

In each sub-form, add:
```tsx
interface LocationFormProps extends SubFormProps<LocationFormData> {
  nameInputRef?: React.RefObject<HTMLInputElement>;
}

// Then:
<Input
  ref={nameInputRef}
  id="location-name"
  ...
/>
```

**Step 3: Improve empty state messaging**

In inventory-table.tsx, update the empty state based on whether items mode is active:

```tsx
// Add prop:
interface InventoryTableProps {
  // ... existing
  showItemHint?: boolean;
}

// In empty state:
{showItemHint ? (
  <p className="text-sm text-muted-foreground">
    Switch to Item mode and select a location to add items
  </p>
) : (
  <p className="text-sm text-muted-foreground">
    Create locations and items using the form above
  </p>
)}
```

**Step 4: Commit**

```bash
git add src/components/bulk-add/v2/
git commit -m "feat(bulk-add): add keyboard focus management and contextual empty states"
```

---

## Task 13: Manual Verification

No code changes. Manually test the full flow:

**Verification Checklist:**

1. ☐ Navigate to `/add`
2. ☐ Create a location → appears in inventory table as expandable parent row
3. ☐ Switch to Item mode → location appears in location dropdown
4. ☐ Create an item (select location + category) → appears nested under location
5. ☐ Create a category with 2 definitions → appears in categories table with summary
6. ☐ Click an item row → form populates in item/edit mode with all fields
7. ☐ Edit item name → click Update → table row updates
8. ☐ While editing, make a change, then click another row → dirty confirmation dialog appears
9. ☐ Delete a category that items reference → items' category is cleared (check state)
10. ☐ Save All → entities persist correctly, navigate to dashboard
11. ☐ Keyboard: Enter to submit, Escape to cancel edit

---

## Task 14: Cleanup Old Components

**Files:**
- Delete (optional, can defer): Old bulk-add components that are no longer used

After confirming everything works, the old two-column components can be removed:
- `src/components/bulk-add/bulk-add-locations.tsx`
- `src/components/bulk-add/bulk-add-categories.tsx`
- `src/components/bulk-add/bulk-add-items.tsx`
- `src/components/bulk-add/bulk-item-properties.tsx`

**Only delete after full testing is complete.** Keep them if there's any chance of rollback.

```bash
git add -A
git commit -m "chore(bulk-add): remove deprecated two-column components"
```

---

## Summary

| Task | Description | Files |
|------|-------------|-------|
| 0 | Validate expandable rows | Prototype in v2/ |
| 1 | Create v2 types | v2/types.ts, types.ts |
| 2 | Build inventory table | v2/inventory-table.tsx |
| 3 | Build categories table | v2/categories-table.tsx |
| 4 | Build inline definition builder | v2/form-fields/inline-definition-builder.tsx |
| 5 | Build location form | v2/form-fields/location-form.tsx |
| 6 | Build category form | v2/form-fields/category-form.tsx |
| 7 | Build item form | v2/form-fields/item-form.tsx |
| 8 | Build main form component | v2/bulk-add-form.tsx |
| 9 | Create barrel export | v2/index.ts |
| 10 | Integrate into add.tsx | routes/_app/_layout/add.tsx |
| 11 | Update handleSubmit | routes/_app/_layout/add.tsx |
| 12 | Polish keyboard/empty states | v2 components |
| 13 | Manual verification | N/A |
| 14 | Cleanup old components | Old bulk-add files |
