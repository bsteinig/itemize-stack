# Product Polish Design

## Overview

Make Itemize feel complete and production-ready by addressing unfinished surfaces across five areas: peek feature overhaul, trash recovery, settings simplification, and table UX improvements.

## Goals

1. Transform the peek drawer from a janky hybrid into a polished read-only preview with inline quick-edit
2. Make trash recovery functional (currently UI-only)
3. Simplify settings from 11 placeholder sections to 4 functional ones
4. Improve table loading and empty states

## Non-Goals

- Building new features (grid views, notifications, integrations)
- Major architectural changes
- Mobile-specific optimizations

---

## 1. Peek Feature Overhaul

### Current Problems

- Shows raw IDs instead of resolved category/location names
- Form-based UI creates confusion (is it preview or edit?)
- Missing loading states
- Janky hover button using React state instead of CSS
- No keyboard support
- Fixed narrow width (384px)
- Missing information (tags, description, timestamps)

### New Design

**Concept:** Read-only preview with inline quick-edit for frequently updated fields. Auto-save on blur.

**Layout:**

```
┌─────────────────────────────────────────┐
│ [Asset]  Entity Name            [✕]    │  Header
├─────────────────────────────────────────┤
│ Description text (read-only)            │
│                                         │
│ ┌─────────────────────────────────────┐ │
│ │ Quick Edit                          │ │
│ │ [editable fields per entity type]   │ │
│ └─────────────────────────────────────┘ │
│                                         │
│ Tags: [tag1] [tag2] (read-only)         │
│                                         │
│ Created: Jan 15, 2026                   │
│ Updated: 2 days ago                     │
├─────────────────────────────────────────┤
│ [View Full Details]                     │  Footer
└─────────────────────────────────────────┘
```

**Quick-Edit Fields by Entity:**

| Entity | Quick-Edit | Read-Only |
|--------|------------|-----------|
| Items | Quantity, Condition, Category, Location, Parent Item | Name, Description, Tags, Custom metadata, Timestamps |
| Categories | Parent Category | Name, Description, Item count, Schema preview |
| Locations | Parent Location | Name, Description, Item count |

**Technical Improvements:**

| Issue | Solution |
|-------|----------|
| Raw IDs | Resolve names via existing data loaders |
| Hover button jank | CSS `opacity-0 group-hover:opacity-100 transition-opacity` |
| No keyboard support | Enter on focused row opens peek |
| Narrow width | Increase to `max-w-md` (448px) |
| No loading states | Skeleton UI while fetching |
| Save feedback | Optimistic updates + success toast |

---

## 2. Trash Recovery

### Current State

- UI exists: TrashDialog displays deleted items with "Recover" button
- Backend queries exist: `deletedItems`, `deletedCategories`, `deletedLocations`
- Backend mutations missing: No restore mutations
- Frontend: Recover button logs to console but does nothing

### Implementation

**Backend (itemize-graphql):**

1. Repository methods:
   - `restoreItem(id, userId)` - sets `deleted: false, deletedAt: null`
   - `restoreCategory(id)` - sets `deleted: false, deletedAt: null`
   - `restoreLocation(id)` - sets `deleted: false, deletedAt: null`

2. GraphQL schema additions:
   ```graphql
   type Mutation {
     restoreItem(id: ID!): Item!
     restoreCategory(id: ID!): Category!
     restoreLocation(id: ID!): Location!
   }
   ```

3. Resolvers with workspace membership validation

**Frontend (itemize-web):**

1. Mutation hooks: `useRestoreItem`, `useRestoreCategory`, `useRestoreLocation`
2. Connect TrashDialog recover button to mutations
3. Use existing invalidation registry (already has restore strategies defined)
4. Success toast on restore

---

## 3. Settings Simplification

### Current State

11 sections, only 1 implemented (Import & Export). 9 show "Coming Soon."

### New Structure (4 sections)

#### 3.1 Profile

| Field | Type | Behavior |
|-------|------|----------|
| Display Name | Text input | Editable, saves to user record |
| Avatar | Asset picker | Reuse existing emoji/image picker |
| Email | Text (read-only) | Display only |
| Change Password | Button | Opens password change modal |

#### 3.2 Appearance

| Field | Type | Behavior |
|-------|------|----------|
| Theme | Radio group | Light / Dark / System |

Note: Theme infrastructure already exists (ThemeProvider, mode-toggle). Just needs UI in settings.

#### 3.3 Defaults

| Field | Type | Options |
|-------|------|---------|
| Items Sort | Dropdown | Name, Created, Updated, Condition |
| Items Sort Order | Toggle | Ascending / Descending |
| Categories Sort | Dropdown | Name, Created, Item Count |
| Categories Sort Order | Toggle | Ascending / Descending |
| Locations Sort | Dropdown | Name, Created, Item Count |
| Locations Sort Order | Toggle | Ascending / Descending |

#### 3.4 Import & Export

Already complete. No changes needed.

### Sections to Remove

- Notifications
- Privacy & Security
- Data & Storage
- Categories
- Locations
- Integrations
- Backup

---

## 4. Table Loading States

### Current State

Categories and Locations tables show plain text "Loading..."

### Improvement

Add skeleton table rows matching column structure:

```tsx
<TableRow>
  <TableCell><Skeleton className="h-4 w-32" /></TableCell>
  <TableCell><Skeleton className="h-4 w-24" /></TableCell>
  <TableCell><Skeleton className="h-4 w-16" /></TableCell>
</TableRow>
```

Show 5 skeleton rows during loading.

---

## 5. Table Empty States

### Current State

GenericDataTable shows plain text "No results found."

### Improvement

Use existing illustrations with contextual messaging:

| Context | Illustration | Heading | Message |
|---------|--------------|---------|---------|
| No items | EmptyBox | No items yet | Create your first item to start tracking your inventory. |
| No categories | EmptyBox | No categories yet | Categories help organize items with custom metadata. |
| No locations | EmptyBox | No locations yet | Locations track where your items are stored. |
| Filter returns nothing | NoResults | No results | Try adjusting your search or filters. |

---

## Implementation Plan

### Phase 1: Foundation (Backend + Core UI)

1. Trash recovery backend mutations
2. Trash recovery frontend hooks and connection
3. Settings dialog restructure (remove unused sections)

### Phase 2: Settings Content

4. Appearance section (wire up existing theme toggle)
5. Profile section (name, avatar, password change)
6. Defaults section (sort preferences)

### Phase 3: Peek Overhaul

7. Refactor peek to read-only with quick-edit section
8. Resolve category/location names
9. Add missing display fields (tags, timestamps)
10. CSS hover transition for peek button
11. Increase drawer width
12. Add loading states

### Phase 4: Table Polish

13. Skeleton loading rows for categories/locations
14. Empty state illustrations for all tables

---

## Effort Estimates

| Work Item | Effort | Priority |
|-----------|--------|----------|
| Trash recovery (backend) | Low | High |
| Trash recovery (frontend) | Low | High |
| Settings restructure | Low | High |
| Appearance section | Low | Medium |
| Profile section | Medium | Medium |
| Defaults section | Low | Medium |
| Peek overhaul | Medium | High |
| Table skeleton loading | Low | Medium |
| Table empty states | Low | Medium |

Total estimated effort: Medium (focused polish work, no major new features)
