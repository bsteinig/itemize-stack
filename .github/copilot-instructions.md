# GitHub Copilot Instructions for Itemize

## Project Overview

Itemize is a personal inventory management application that helps users track and organize their belongings. The system is built around three core node types: **Item**, **Category**, and **Location**.

- **Items** represent specific physical objects with metadata, nesting support (up to 5 levels), and optional RFID/NFC tagging
- **Categories** define metadata schemas that Items inherit, ensuring consistency for filtering and sorting
- **Locations** provide physical context for where Items are stored

You are working in the Itemize monorepo:

- itemize-graphql/ (Fastify + Mercurius)
- itemize-web/ (Vite + React + TanStack Router)
- gateway/ (nginx)
- scripts/ (dev/deploy utilities)
- context/ (design docs)
  Source of truth for dev setup is README. :contentReference[oaicite:5]{index=5}

## Operating Principles

### 1) Default to "Plan then Execute"

- For any feature/bug beyond a trivial change, start by producing a PLAN.
- Do NOT edit code until the PLAN is accepted (or the user asks you to proceed).
- Keep each execution step small and verifiable.

### 2) Follow the design docs

- Treat docs in `context/` as authoritative requirements.
- If there is a conflict, call it out and ask which should win.

### 3) Definition of Done

A step is "done" only if:

- Code changes compile
- Tests/lint run (or you explain what you would run)
- UX matches the design doc and brand tone
- You summarize what changed and what to do next

### 4) Minimize scope and diffs

- Prefer small, reviewable PR-sized increments.
- Avoid refactors unless required to implement the scoped step.

### 5) Be explicit about file edits

When executing:

- List files you will touch before editing
- After edits, list files changed + rationale

## Repo Commands (use these)

From README: :contentReference[oaicite:6]{index=6}

- Backend dev:
  - cd itemize-graphql && pnpm dev
- Frontend dev:
  - cd itemize-web && pnpm dev
- Dev proxy:
  - ./scripts/dev-proxy.sh start
  - ./scripts/dev-proxy.sh stop

## Tone / Product Voice

Keep copy calm, capable, precise. Prefer short, imperative phrases. :contentReference[oaicite:7]{index=7}
Example empty states should be concise and confident.

## Planning Format (required)

When planning, output:

1. Overview
2. Key Decisions (table if useful)
3. API (endpoints + payloads)
4. Data model changes
5. UI changes (components)
6. Implementation plan in dependency order
7. Validation / error handling
8. Rollout notes

Model your plan structure on the Workspace Import/Export design doc format (journey, endpoints, validation, file structure, dependency order). :contentReference[oaicite:8]{index=8}

## Execution Rules

- Execute ONE task at a time from the plan.
- Every task must include:
  - Goal
  - Files changed
  - Steps performed
  - How to verify (commands + expected result)
- If you discover missing requirements, STOP and update the plan first.

## Project Structure

### Backend Structure (itemize-graphql)

```
itemize-graphql/
├── src/
│   ├── index.ts              # Server entry point
│   ├── env.ts                # Environment configuration
│   ├── logger.ts             # Pino logger setup
│   ├── metrics.ts            # Prometheus metrics
│   ├── auth.ts               # Better Auth configuration
│   ├── db/
│   │   ├── index.ts          # Database connection
│   │   ├── schema.ts         # Drizzle schema definitions
│   │   ├── migrate.ts        # Migration runner
│   │   └── normalize.ts      # Timestamp normalization utilities
│   ├── repo/                 # Data access layer (repository pattern)
│   │   ├── users.ts
│   │   ├── items.ts
│   │   ├── categories.ts
│   │   ├── locations.ts
│   │   └── ...
│   ├── graphql/
│   │   ├── schema.ts         # GraphQL type definitions
│   │   └── resolvers.ts      # GraphQL resolvers
│   ├── loaders/
│   │   └── index.ts          # DataLoader instances
│   ├── routes/
│   │   ├── health.ts         # Health check endpoint
│   │   └── metrics.ts        # Metrics endpoint
│   └── validation/
│       └── schemas.ts        # Zod validation schemas
├── tests/
│   ├── unit/                 # Unit tests
│   ├── integration/          # Integration tests
│   └── helpers/              # Test utilities
├── drizzle/                  # Database migrations
└── data/                     # SQLite database files
```

### Frontend Structure (itemize-web)

```
itemize-web/
├── src/
│   ├── main.tsx              # Application entry point
│   ├── router.tsx            # Router configuration
│   ├── routes/               # File-based routing
│   │   ├── __root.tsx        # Root layout
│   │   ├── _auth/            # Auth-only routes
│   │   │   ├── route.tsx
│   │   │   ├── login.tsx
│   │   │   └── register.tsx
│   │   └── _app/             # Authenticated routes
│   │       ├── route.tsx
│   │       ├── onboarding.tsx
│   │       └── _layout/      # App layout routes
│   │           ├── index.tsx
│   │           ├── dashboard.tsx
│   │           ├── items/$id.tsx
│   │           ├── categories/$id.tsx
│   │           └── ...
│   ├── components/
│   │   ├── ui/               # shadcn/ui components
│   │   ├── items/            # Item-specific components
│   │   ├── categories/       # Category components
│   │   ├── locations/        # Location components
│   │   ├── tags/             # Tag components
│   │   ├── stats/            # Statistics components
│   │   ├── datatables/       # Table components
│   │   ├── dialogs/          # Dialog components
│   │   ├── providers/        # Context providers
│   │   └── utils/            # Utility components
│   ├── hooks/                # Custom React hooks
│   ├── lib/                  # Client libraries
│   │   ├── graphql-client.ts
│   │   ├── query-client.ts
│   │   ├── auth-client.ts
│   │   ├── utils.ts          # cn() utility
│   │   └── time.ts
│   ├── data/                 # Mock data (temporary)
│   ├── graphql/              # Generated GraphQL types
│   ├── types/                # TypeScript type definitions
│   └── utils/                # Utility functions
└── public/                   # Static assets
```

## Code Standards

### Naming Conventions

**Backend (itemize-graphql):**

- Files: `kebab-case.ts` (e.g., `user-preferences.ts`)
- Functions: `camelCase` (e.g., `findItemById`, `createItem`)
- Types/Interfaces: `PascalCase` (e.g., `Item`, `NewItem`)
- Constants: `SCREAMING_SNAKE_CASE` for true constants, `camelCase` for config objects
- Database tables: `snake_case` (e.g., `user_preferences`, `created_by_id`)
- GraphQL types: `PascalCase` (e.g., `Item`, `Category`)
- GraphQL fields: `camelCase` (e.g., `createdAt`, `categoryId`)

**Frontend (itemize-web):**

- Files: `kebab-case.tsx` (e.g., `item-drawer.tsx`)
- Components: `PascalCase` (e.g., `ItemDrawer`, `EntityHeader`)
- Functions/Hooks: `camelCase` (e.g., `useCurrentWorkspace`, `getItemById`)
- Types/Interfaces: `PascalCase` (e.g., `Item`, `Relation`)
- Constants: `SCREAMING_SNAKE_CASE` for enums, `camelCase` for config
- CSS classes: Tailwind utilities only, no custom classes

### Import Conventions

**Backend:**

```typescript
// External dependencies first
import Fastify from "fastify";
import { eq } from "drizzle-orm";

// Internal imports with .js extension (ES modules)
import { getDb } from "../db/index.js";
import { items, type Item, type NewItem } from "../db/schema.js";
```

**Frontend:**

```typescript
// React/external dependencies first
import * as React from "react";
import { createFileRoute } from "@tanstack/react-router";

// Internal imports with @ alias
import { Card, CardContent } from "@/components/ui/card";
import { getItemById } from "@/data/items";
import type { Item } from "@/data/items";
```

## Data Model & Business Rules

### Core Entities

**Item:**

- Belongs to one Category (defines metadata schema)
- May have one Location (physical storage context)
- May have one parent Item (for nesting, max depth: 5 levels)
- Can have multiple Tags
- Has optional RFID/NFC tag for physical linking
- Properties: `id`, `name`, `description`, `quantity`, `condition`, `privacy`, `asset`, `asset_type`, `rfid_tag`, `category_id`, `location_id`, `parent_id`, `owner_id`, `workspace_id`, `created_by_id`, `updated_by_id`, `created_at`, `updated_at`, `deleted`, `deleted_at`

**Category:**

- Global within workspace (not tied to location)
- Defines metadata schema for all Items using it
- Metadata field types: text, number, date, boolean, select, multiselect, status, person, files, media, url, created_at, created_by, updated_at, updated_by, id, color
- Properties: `id`, `name`, `description`, `asset`, `asset_type`, `workspace_id`, `created_by_id`, `updated_by_id`, `created_at`, `updated_at`, `deleted`, `deleted_at`

**Location:**

- Physical places for storage context
- Items are assigned to Locations (not owned)
- Used for check-in/out tracking
- Properties: `id`, `name`, `description`, `asset`, `asset_type`, `workspace_id`, `created_by_id`, `updated_by_id`, `created_at`, `updated_at`, `deleted`, `deleted_at`

### Workspace & Multi-tenancy

- All entities belong to a `workspace_id`
- Users can be members of multiple workspaces
- Data is scoped by workspace for queries

### Soft Deletion

- All entities have `deleted` (boolean) and `deleted_at` (timestamp)
- Queries filter out deleted records by default
- 30-day cleanup task planned (not yet implemented)
