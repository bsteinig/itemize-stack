# GitHub Copilot Instructions for Itemize

## Project Overview

Itemize is a personal inventory management application with three core entities:

- **Item**: Physical objects with metadata, nesting (max 5 levels), optional RFID/NFC tagging
- **Category**: Defines metadata schemas that Items inherit
- **Location**: Physical storage context for Items

## Repository Structure

```
itemize-stack/
├── itemize-graphql/    # Backend: Fastify + Mercurius GraphQL
├── itemize-web/        # Frontend: Vite + React + TanStack Router
├── gateway/            # Nginx dev proxy config (prod uses Traefik)
├── scripts/            # Dev/deploy utilities
└── context/            # Design docs (authoritative requirements)
```

## Commands

### Full Stack Development

```bash
./dev.sh              # Starts Postgres, backend, frontend, nginx (http://localhost:9090)
./dev.sh -v           # Verbose output
```

### Backend (itemize-graphql/)

```bash
pnpm dev              # Dev server with hot reload
pnpm build            # TypeScript compile
pnpm lint             # ESLint
pnpm format           # Prettier

# Testing
pnpm test             # All tests
pnpm test:unit        # Unit tests only
pnpm test:integration # Integration tests only

# Single test file
pnpm vitest run tests/unit/search.test.ts

# Tests matching pattern
pnpm vitest run -t "should find items by exact name"

# Database
pnpm db:generate      # Generate migrations after schema changes
pnpm db:migrate       # Apply migrations
```

### Frontend (itemize-web/)

```bash
pnpm dev              # Vite dev server
pnpm build            # Build for production
pnpm lint             # ESLint
pnpm test             # All tests
```

## Architecture

### Backend Patterns

- **Repository pattern**: Data access in `src/repo/` (one file per entity)
- **DataLoaders**: Batch loading in `src/loaders/` for efficient GraphQL resolution
- **Validation**: Zod schemas in `src/validation/schemas.ts`
- **Auth**: Better Auth with Argon2 password hashing

### Frontend Patterns

- **File-based routing**: TanStack Router in `src/routes/`
  - `_auth/` - Public auth routes (login, register)
  - `_app/` - Authenticated routes
  - `_app/_layout/` - Main app layout with sidebar
- **Query invalidation**: Centralized system in `src/lib/invalidation-registry.ts`
  - Use `invalidationRegistry.invalidate()` in mutation hooks
  - Use `useBulkMutation` for operations creating 5+ entities
- **Query keys**: Factory functions in `src/lib/query-keys.ts`
- **Components**: shadcn/ui in `src/components/ui/`, domain components organized by entity

### Multi-tenancy

All entities belong to a `workspace_id`. Queries are scoped by workspace.

### Soft Deletion

All entities have `deleted` (boolean) and `deleted_at` (timestamp). Queries filter out deleted records by default.

## Code Conventions

### Naming

| Context | Convention | Example |
|---------|------------|---------|
| Files | kebab-case | `user-preferences.ts` |
| Functions | camelCase | `findItemById` |
| Types/Interfaces | PascalCase | `Item`, `NewItem` |
| DB tables/columns | snake_case | `created_by_id` |
| GraphQL types | PascalCase | `Item` |
| GraphQL fields | camelCase | `createdAt` |
| React components | PascalCase | `ItemDrawer` |
| CSS | Tailwind only | No custom classes |

### Imports

**Backend** (ES Modules - use `.js` extension):
```typescript
import Fastify from "fastify";
import { getDb } from "../db/index.js";
import { items, type Item } from "../db/schema.js";
```

**Frontend** (use `@/` alias):
```typescript
import * as React from "react";
import { Card } from "@/components/ui/card";
import type { Item } from "@/types/item";
```

### TypeScript

- Strict mode enabled
- Prefix unused vars with `_` (e.g., `_unusedParam`)

## Testing

Use test helpers from `tests/helpers/database.ts`:

```typescript
import { useDatabaseTest, createTestUser, createTestWorkspace } from "../../helpers/database.js";

describe("Feature", () => {
  useDatabaseTest();  // Sets up in-memory SQLite per test

  it("should do something", async () => {
    const { user } = await createTestUser({ email: "test@example.com" });
    const { workspace } = await createTestWorkspace({ ownerId: user.id });
    // ... test logic
  });
});
```

## Data Model

### Core Entities

- **Item**: Belongs to one Category, may have one Location and one parent Item (max 5 levels nesting)
- **Category**: Global within workspace, defines metadata schema for Items
- **Location**: Physical places, Items are assigned (not owned) to Locations

### Entity Relationships

```
Workspace (multi-tenant scope)
├── Categories (define metadata schemas)
├── Locations (physical places)
├── Tags (cross-entity tagging)
└── Items
    ├── belongs to Category
    ├── may have Location
    ├── may have parent Item
    └── can have Tags
```

## Design Guidelines

- Follow docs in `context/` as authoritative requirements
- UI patterns: See `itemize-web/DESIGN_GUIDELINES.md`
- Tone: Calm, capable, precise. Short imperative phrases.
