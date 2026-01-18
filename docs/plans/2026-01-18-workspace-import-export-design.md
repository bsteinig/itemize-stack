# Workspace Import/Export Feature Design

**Date:** 2026-01-18
**Status:** Approved

## Overview

Add the ability for users to export their workspace data as a compressed zip file and import it to create or replace a workspace. This enables backup/restore workflows and workspace migration.

## Key Decisions

| Aspect | Decision |
|--------|----------|
| Member data | Not exported; importing user becomes sole admin |
| Item history | Optional checkbox at export time |
| Onboarding import | Creates new workspace |
| Settings import | Replaces existing workspace (with warning dialog) |
| File format | Zip with multiple JSON files + manifest |
| IDs | Fresh UUIDs generated on import, relationships remapped |
| API | REST endpoints (simpler for binary file handling) |
| Validation | Full validation before any DB writes |

## Export Flow

### User Journey

1. User navigates to workspace management page → Settings tab
2. Clicks "Export Workspace" button
3. Modal appears with checkbox: "Include item history" (unchecked by default)
4. User clicks "Export" → browser downloads `workspace-export-YYYY-MM-DD.zip`

### API Endpoint

```
GET /api/workspaces/:id/export?includeHistory=true|false
Authorization: Bearer token
Response: application/zip stream
```

### Export Logic

1. Verify user has access to workspace (existing auth middleware)
2. Query all workspace entities via Drizzle
3. Build JSON files for each entity type
4. Create manifest.json with version, export date, workspace name, options
5. Zip everything using `archiver` library
6. Stream zip to response

### Entities Exported (dependency order)

- workspace metadata (name, icon, privacy)
- categories
- locations
- tags
- metadataDefinitions
- items
- tagInstances
- metadata
- (optional) itemHistory + itemHistoryDetails

## Import Flow — Onboarding

### User Journey

1. New user completes authentication, lands on onboarding page
2. Sees existing UI: create workspace with name + icon
3. New option: "Or import from backup" link/button
4. Clicking it shows file picker for `.zip` file
5. After selecting file, system validates and shows preview (workspace name, entity counts)
6. User confirms → workspace created, redirected to dashboard

### API Endpoint

```
POST /api/workspaces/import
Authorization: Bearer token
Content-Type: multipart/form-data
Body: { file: <zip>, mode: "create" }

Response (success): { workspaceId: "new-uuid", summary: { items: 42, categories: 5, ... } }
Response (validation error): { error: "validation", details: [...] }
```

### Import Logic (create mode)

1. Parse zip, extract all JSON files
2. Validate manifest version compatibility
3. Validate all entity JSON against Zod schemas
4. If validation fails → return errors, no DB writes
5. If valid:
   - Create new workspace with importing user as admin
   - Generate new UUIDs for all entities
   - Build ID mapping table (oldId → newId)
   - Insert entities in dependency order, remapping foreign keys
   - Return success with summary

## Import Flow — Workspace Management (Replace)

### User Journey

1. User is on workspace management page → Settings tab
2. Sees "Import Workspace" button (near Export button)
3. Clicks it → file picker for `.zip` file
4. After selecting file, system validates and shows preview with warning dialog:
   - "This will replace all data in [Workspace Name]"
   - Shows entity counts that will be deleted and replaced
   - Red warning styling, requires confirmation
5. User confirms → existing data deleted, imported data written
6. Success toast, page refreshes with new data

### API Endpoint

```
POST /api/workspaces/import
Authorization: Bearer token
Content-Type: multipart/form-data
Body: { file: <zip>, mode: "replace", workspaceId: "existing-uuid" }
```

### Import Logic (replace mode)

1. Same validation steps as create mode
2. Verify user has admin access to target workspace
3. If valid, within a transaction:
   - Delete all existing entities for workspace (reverse dependency order)
   - Keep workspace record, update name/icon/privacy from import
   - Insert new entities with fresh IDs
   - Preserve workspace membership (importing user stays admin)
4. If any step fails → transaction rollback, return error

## Zip File Structure

```
workspace-export-2026-01-18.zip
├── manifest.json
├── workspace.json
├── categories.json
├── locations.json
├── tags.json
├── items.json
├── tag-instances.json
├── metadata-definitions.json
├── metadata.json
└── history/                    # only present if history included
    ├── item-history.json
    └── item-history-details.json
```

### manifest.json

```json
{
  "version": "1.0",
  "exportedAt": "2026-01-18T14:30:00Z",
  "workspaceName": "My Inventory",
  "includesHistory": false,
  "entityCounts": {
    "categories": 5,
    "locations": 3,
    "tags": 12,
    "items": 142,
    "tagInstances": 87,
    "metadataDefinitions": 4,
    "metadata": 284
  }
}
```

### Entity JSON Format

Arrays of entity objects with original IDs:

```json
[
  {
    "id": "original-uuid",
    "name": "Widget A",
    "categoryId": "cat-uuid",
    "locationId": "loc-uuid",
    "sku": "WGT-001",
    "quantity": 50
  }
]
```

## ID Remapping

During import, build a mapping table as entities are processed in dependency order:

```typescript
const idMap = new Map<string, string>();  // oldId → newId

// Processing order:
// 1. workspace (generate new ID if create mode)
// 2. categories → generate new IDs, store in map
// 3. locations → generate new IDs, store in map
// 4. tags → generate new IDs, store in map
// 5. metadataDefinitions → generate new IDs, remap categoryId
// 6. items → generate new IDs, remap categoryId + locationId
// 7. tagInstances → remap tagId + targetId
// 8. metadata → remap itemId + definitionId
// 9. (optional) history → remap itemId
```

## Validation

Each entity file validated against Zod schemas before any DB writes:

- Required fields present
- Correct data types
- Foreign key references exist within the export
- No duplicate IDs within a file

### Error Response

```json
{
  "error": "validation",
  "details": [
    { "file": "items.json", "index": 12, "field": "categoryId", "message": "References non-existent category 'abc-123'" },
    { "file": "items.json", "index": 45, "field": "quantity", "message": "Expected number, got string" }
  ]
}
```

## UI Components

### Workspace Settings Tab

Two new buttons alongside existing archive/delete:
- "Export Workspace" — primary/outline style
- "Import Workspace" — secondary/outline style

### Export Modal

- Title: "Export Workspace"
- Checkbox: "Include item history" with helper text
- Cancel / Export buttons
- Loading state while zip generates

### Import Modal

Shared by onboarding and settings:
- File drop zone / file picker (accepts `.zip` only)
- Validation spinner after file selected
- If valid: preview with workspace name + entity counts
- If invalid: error list with details
- Cancel / Import buttons

### Replace Warning Dialog (settings only)

- Destructive dialog pattern (red accent)
- Title: "Replace workspace data?"
- Body explaining permanent deletion
- Cancel / "Replace Data" (red button)

### Onboarding Page

- Below create workspace form: divider with "or"
- "Import from backup" link opening import modal

## Technical Implementation

### Backend Dependencies

- `archiver` — create zip files (streaming)
- `unzipper` or `yauzl` — extract zip files
- `@fastify/multipart` — handle file uploads

### New Files (Backend)

```
itemize-graphql/src/
├── routes/
│   └── workspace-transfer.ts    # REST endpoints
├── services/
│   └── workspace-transfer/
│       ├── export.ts            # export logic
│       ├── import.ts            # import logic
│       ├── validation.ts        # Zod schemas
│       └── id-remapper.ts       # ID mapping utility
```

### New Files (Frontend)

```
itemize-web/src/
├── components/workspace/
│   ├── export-modal.tsx
│   ├── import-modal.tsx
│   └── replace-warning-dialog.tsx
├── hooks/
│   └── use-workspace-transfer.ts  # REST endpoint wrappers
```

### Error Handling

- Network errors → toast with retry option
- Validation errors → display in modal
- Server errors during import → transaction rollback, generic error message

### File Size

No explicit limit initially. Can add limits later if needed.
