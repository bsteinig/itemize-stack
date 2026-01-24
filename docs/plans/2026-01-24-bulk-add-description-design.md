# Bulk Add Description Field

**Date:** 2026-01-24  
**Status:** Ready for implementation

## Overview

Add an opt-in description field to items on the main bulk add page. The field should not crowd the UI by default—users explicitly enable it per item.

## UI Behavior

### Opt-in Mechanism

- Each item row gets a small notes icon button positioned next to the name input field
- The icon uses ghost variant styling to remain subtle in the default view
- Clicking the icon reveals a description input below the name field

### Description Field

- Single-line text input appearing directly below the name field
- A small X button appears next to the description field to remove it
- Clicking X hides the description field and clears its value
- The icon button shows filled state when description has content

### Visual Layout

```
Default (description hidden):
┌─────────────────────────────────────────────────────────────┐
│ [▶] [🎯] [Name input________________] [📝] [🗑]             │
└─────────────────────────────────────────────────────────────┘

With description enabled:
┌─────────────────────────────────────────────────────────────┐
│ [▶] [🎯] [Name input________________] [📝] [🗑]             │
│         [Description input___________________] [✕]          │
└─────────────────────────────────────────────────────────────┘
```

## Data Model

### Type Changes

In `components/bulk-add/types.ts`, add to `BulkItem`:

```typescript
interface BulkItem {
  // ... existing fields
  description?: string;
  showDescription?: boolean;
}
```

### State Behavior

- Click notes icon → set `showDescription: true`
- Click X to remove → set `showDescription: false` and `description: undefined`
- Description value persists as user types
- On submit, `description` included in mutation payload

### Backend

No changes needed—`items` table already has a nullable `description` column.

## Implementation Scope

### Files to Modify

1. **`itemize-web/src/components/bulk-add/types.ts`**
   - Add `description?: string` and `showDescription?: boolean` to `BulkItem`

2. **`itemize-web/src/components/bulk-add/bulk-add-items.tsx`**
   - Add notes icon button next to name input
   - Conditionally render description input row when `showDescription` is true
   - Add X button to remove description
   - Wire up state handlers

3. **`itemize-web/src/routes/_app/_layout/add.tsx`**
   - Ensure description passed through in submit mutation payload

### Out of Scope

- Location-based bulk-add sheet
- Category-based bulk-add sheet
- Backend/schema changes

### Icon

Use `IconNotes` or `IconFileDescription` from Tabler icons.
