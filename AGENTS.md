# AGENTS.md - Itemize Stack

This document provides guidelines for AI coding agents working in this repository.

## Project Overview

Itemize is a personal inventory management application with three core entities:
- **Item**: Physical objects with metadata, nesting (max 5 levels), and optional RFID/NFC tagging
- **Category**: Defines metadata schemas that Items inherit
- **Location**: Physical storage context for Items

## Repository Structure

```
itemize-stack/
├── itemize-graphql/    # Backend: Fastify + Mercurius GraphQL server
├── itemize-web/        # Frontend: Vite + React + TanStack Router
├── gateway/            # Nginx config for the local dev proxy (prod routing is via Traefik labels)
├── scripts/            # Dev/deploy utility scripts
└── context/            # Design documents (authoritative requirements)
```

## Build, Lint, and Test Commands

** When Developing, assume dev server is started via `./dev.sh` from repo root. **

### Backend (itemize-graphql/)

```bash
# Development
pnpm dev                    # Start dev server with hot reload

# Build
pnpm build                  # TypeScript compile

# Lint & Format
pnpm lint                   # Run ESLint
pnpm lint:fix               # Auto-fix lint issues
pnpm format                 # Format with Prettier
pnpm format:check           # Check formatting

# Testing
pnpm test                   # Run all tests
pnpm test:watch             # Watch mode
pnpm test:unit              # Run unit tests only
pnpm test:integration       # Run integration tests only
pnpm test:coverage          # Run with coverage

# Run a single test file
pnpm vitest run tests/unit/search.test.ts
pnpm vitest run tests/unit/repo/users.test.ts

# Run tests matching a pattern
pnpm vitest run -t "should find items by exact name"

# Database
pnpm db:generate            # Generate migrations after schema changes
pnpm db:migrate             # Apply migrations
```

### Frontend (itemize-web/)

```bash
# Development
pnpm dev                    # Start Vite dev server

# Build
pnpm build                  # Build for production

# Lint & Format
pnpm lint                   # Run ESLint
pnpm lint:fix               # Auto-fix lint issues
pnpm format                 # Format with Prettier

# Testing
pnpm test                   # Run all tests
```

### Full Stack Development

```bash
# Recommended: Use the dev script from repo root
./dev.sh                    # Starts Postgres, backend, frontend, and nginx proxy
./dev.sh -v                 # Verbose output

# Access at http://localhost:9090
```

## Code Style Guidelines

### Naming Conventions

**Backend (TypeScript):**
- Files: `kebab-case.ts` (e.g., `user-preferences.ts`)
- Functions: `camelCase` (e.g., `findItemById`, `createItem`)
- Types/Interfaces: `PascalCase` (e.g., `Item`, `NewItem`)
- Constants: `SCREAMING_SNAKE_CASE` for true constants
- Database tables: `snake_case` (e.g., `user_preferences`)
- GraphQL types: `PascalCase`, fields: `camelCase`

**Frontend (React/TypeScript):**
- Files: `kebab-case.tsx` (e.g., `item-drawer.tsx`)
- Components: `PascalCase` (e.g., `ItemDrawer`)
- Functions/Hooks: `camelCase` (e.g., `useCurrentWorkspace`)
- CSS: Tailwind utilities only, no custom classes

### Import Conventions

**Backend (ES Modules - use `.js` extension):**
```typescript
// External dependencies first
import Fastify from "fastify";
import { eq } from "drizzle-orm";

// Internal imports with .js extension
import { getDb } from "../db/index.js";
import { items, type Item } from "../db/schema.js";
```

**Frontend (use `@/` alias):**
```typescript
// React/external dependencies first
import * as React from "react";
import { createFileRoute } from "@tanstack/react-router";

// Internal imports with @ alias
import { Card, CardContent } from "@/components/ui/card";
import type { Item } from "@/data/items";
```

### Formatting (Prettier)

Both projects use similar Prettier configs:
- Semicolons: required
- Single quotes: yes
- Trailing commas: `es5`
- Tab width: 2 spaces
- Arrow parens: `always` (backend) / `avoid` (frontend)

### TypeScript

- Strict mode enabled in both projects
- Target: ES2022
- Backend: `noUnusedLocals`, `noUnusedParameters`, `noImplicitReturns`
- Frontend: Uses bundler module resolution with `@/` path alias
- Unused vars: Prefix with `_` to ignore (e.g., `_unusedParam`)

### Shared Types (Frontend)

Use centralized type definitions from `src/types/base-entity.ts`. Do not create local union types.

**EntityType** - Use for entity type discrimination:
```typescript
import { EntityType } from '@/types/base-entity';

// As a type annotation
const type: EntityType = 'item';  // string literals work

// As enum-like values
if (type === EntityType.category) { ... }
```

**Asset** - Use for asset type discrimination (icon, color, emoji):
```typescript
import { Asset } from '@/types/base-entity';
```

### Error Handling

- Use Zod for validation schemas (`src/validation/schemas.ts`)
- Repository functions return typed results
- Soft deletion: All entities have `deleted` (boolean) and `deleted_at` (timestamp)
- Queries filter out deleted records by default

### Testing Conventions

- Test files: `*.test.ts` in `tests/unit/` or `tests/integration/`
- Use `describe` and `it` blocks from Vitest
- Use test helpers from `tests/helpers/database.ts`:
  ```typescript
  import { useDatabaseTest, createTestUser, createTestWorkspace } from "../../helpers/database.js";
  
  describe("Feature", () => {
    useDatabaseTest();  // Sets up clean database per test
    
    it("should do something", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      // ... test logic
    });
  });
  ```

## Operating Principles

1. **Plan then Execute**: For non-trivial changes, create a plan before editing code
2. **Follow design docs**: Treat `context/` documents as authoritative requirements
3. **Definition of Done**: Code compiles, tests pass, UX matches design
4. **Minimize scope**: Prefer small, reviewable increments
5. **Be explicit**: List files to touch before editing, summarize changes after

## Key Architecture Notes

- Multi-tenancy: All entities belong to a `workspace_id`
- DataLoaders: Used for efficient GraphQL resolution (`src/loaders/`)
- Repository pattern: Data access in `src/repo/`
- Authentication: Better Auth with Argon2 password hashing
- Database: PostgreSQL with Drizzle ORM
