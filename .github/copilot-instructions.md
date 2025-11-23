# GitHub Copilot Instructions for Itemize

## Project Overview

Itemize is a personal inventory management application that helps users track and organize their belongings. The system is built around three core node types: **Item**, **Category**, and **Location**.

- **Items** represent specific physical objects with metadata, nesting support (up to 5 levels), and optional RFID/NFC tagging
- **Categories** define metadata schemas that Items inherit, ensuring consistency for filtering and sorting
- **Locations** provide physical context for where Items are stored

This is a **monorepo** containing two primary packages:

- `itemize-graphql`: Backend GraphQL server
- `itemize-web`: Frontend React application

## Priority Guidelines

When generating code for this repository:

1. **Version Compatibility**: Always use the exact versions specified below. Never suggest features not available in these versions
2. **Architectural Consistency**: Maintain the layered architecture and established boundaries between frontend and backend
3. **Codebase Patterns**: Follow existing patterns for naming, structure, error handling, and testing
4. **Brand Identity**: Use established visual design system (Emerald Green `#00B37E`, Geist Sans/Mono fonts, Tabler icons)
5. **Code Quality**: Prioritize type safety, maintainability, and consistency with existing code

## Technology Stack & Exact Versions

### Backend (itemize-graphql)

| Technology  | Version                | Purpose                             |
| ----------- | ---------------------- | ----------------------------------- |
| Node.js     | ES2022 target          | Runtime environment                 |
| TypeScript  | ^5.9.3                 | Type-safe language                  |
| Fastify     | ^5.6.1                 | Web server framework                |
| Mercurius   | ^16.4.0                | GraphQL server plugin               |
| GraphQL     | ^16.11.0               | API query language                  |
| Drizzle ORM | ^0.44.6                | Database ORM                        |
| SQLite      | better-sqlite3 ^12.4.1 | Database (production-ready for MVP) |
| Better Auth | ^1.3.28                | Authentication library              |
| Zod         | ^4.1.12                | Schema validation                   |
| Vitest      | ^3.2.4                 | Testing framework                   |
| Pino        | ^10.0.0                | Logging                             |
| ESLint      | ^9.37.0                | Linting                             |
| Prettier    | ^3.6.2                 | Code formatting                     |

**Language Features**: Use only ES2022 features (no ES2023+ features like `Array.prototype.toSorted`)

### Frontend (itemize-web)

| Technology      | Version      | Purpose                       |
| --------------- | ------------ | ----------------------------- |
| React           | ^19.0.0      | UI framework                  |
| TypeScript      | ^5.7.2       | Type-safe language            |
| Vite            | ^7.1.7       | Build tool                    |
| TanStack Router | ^1.132.0     | File-based routing            |
| TanStack Query  | ^5.90.5      | Data fetching & caching       |
| GraphQL Request | ^7.3.1       | GraphQL client                |
| Radix UI        | Various ^1.x | Unstyled component primitives |
| Tailwind CSS    | ^4.0.6       | Utility-first styling         |
| Tabler Icons    | ^3.35.0      | Icon library                  |
| shadcn/ui       | ^3.4.0       | Component patterns            |
| Better Auth     | ^1.3.28      | Client-side auth              |
| Zod             | ^4.1.12      | Schema validation             |
| date-fns        | ^4.1.0       | Date utilities                |
| Vitest          | ^3.0.5       | Testing framework             |

**Language Features**: Use ES2022 + JSX. React 19 uses automatic JSX runtime (`import * as React from 'react'` not required in JSX files, but use it for hooks/types)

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

### TypeScript Standards

**Both projects use strict TypeScript:**

```typescript
// ✓ Good: Explicit types, especially for function returns
export async function findItemById(id: string): Promise<Item | undefined> {
  const db = await getDb();
  const result = await db.select().from(items).where(eq(items.id, id)).limit(1);
  return result[0] ? normalizeTimestamps(result[0]) : undefined;
}

// ✓ Good: Type imports for type-only references
import type { Item } from '@/data/items';

// ✗ Avoid: any types (use unknown or specific types)
function processData(data: any) { ... }

// ✓ Good: Proper type narrowing
function processData(data: unknown) {
  if (typeof data === 'string') { ... }
}
```

**Unused Variables:**

- Prefix unused parameters with `_` (e.g., `_schema`, `_execution`)
- Both projects enforce this via ESLint: `argsIgnorePattern: '^_'`

### Error Handling

**Backend pattern:**

```typescript
// Repository functions return undefined for not found
export async function findItemById(id: string): Promise<Item | undefined> {
  const db = await getDb();
  const result = await db.select().from(items).where(eq(items.id, id)).limit(1);
  return result[0] ? normalizeTimestamps(result[0]) : undefined;
}

// GraphQL resolvers handle nullability
// Server-level errors are logged via Pino
fastify.log.error(error, "Failed to start server");
```

**Frontend pattern:**

```typescript
// Handle undefined data from queries
if (!item) {
  return (
    <div className="flex items-center justify-center flex-1">
      <p className="text-muted-foreground">Item not found</p>
    </div>
  );
}

// Use React error boundaries for component errors
// TanStack Query handles loading/error states
```

### Logging

**Backend only:**

- Use Pino logger via `fastify.log` or imported `logger`
- Log levels: `info` for normal operations, `error` for failures, `warn` for issues

```typescript
fastify.log.info({ operationName, duration }, "GraphQL operation completed");
fastify.log.error(error, "Authentication Error");
```

**Frontend:**

- Use `console.log` for development debugging
- No production logging framework currently

### Component Patterns (Frontend)

**Component structure:**

```tsx
// 1. React import (for hooks/types, not required for JSX)
import * as React from "react";

// 2. TanStack Router (if applicable)
import { createFileRoute, useNavigate } from "@tanstack/react-router";

// 3. UI components
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";

// 4. Data/utilities
import { getItemById, type Item } from "@/data/items";
import { cn } from "@/lib/utils";

// 5. Route definition (for route files)
export const Route = createFileRoute("/_app/_layout/items/$id")({
  component: ItemDetailPage,
});

// 6. Component definition
function ItemDetailPage() {
  const { id } = Route.useParams();
  // Component logic...
  return (
    <div className="h-full flex flex-col p-6 space-y-6">
      {/* JSX content */}
    </div>
  );
}
```

**State management:**

- Local state: `React.useState` for component state
- Server state: TanStack Query hooks (to be implemented - currently using mock data)
- Global state: Context API via `providers/` (AuthContext, AppContext)
- Form state: `@tanstack/react-form` for complex forms

**Styling:**

- Use Tailwind CSS utility classes exclusively
- Use `cn()` helper from `@/lib/utils` for conditional classes
- Component variants via `class-variance-authority` (if needed)

```tsx
<Button className={cn("w-full", isLoading && "opacity-50")}>Submit</Button>
```

### Database Patterns (Backend)

**Schema definition (Drizzle):**

```typescript
export const items = sqliteTable("items", {
  id: text("id").primaryKey(),
  name: text("name").notNull(),
  createdAt: integer("created_at", { mode: "timestamp" })
    .notNull()
    .default(sql`(strftime('%s', 'now'))`),
  // Foreign keys with proper references
  categoryId: text("category_id").references(() => categories.id),
});
```

**Repository pattern:**

- All database access goes through `repo/` functions
- Functions return Promises with proper types
- Soft delete: set `deleted = true` and `deletedAt`

```typescript
export async function deleteItem(id: string): Promise<boolean> {
  const db = await getDb();
  const result = await db
    .update(items)
    .set({ deleted: true, deletedAt: new Date() })
    .where(eq(items.id, id));
  return result.changes > 0;
}
```

**Timestamp normalization:**

- SQLite stores timestamps as Unix seconds
- Use `normalizeTimestamps()` or `normalizeTimestampsArray()` to convert to JavaScript Dates

```typescript
import { normalizeTimestamps } from "../db/normalize.js";

const result = await db.select().from(items).where(eq(items.id, id)).limit(1);
return result[0] ? normalizeTimestamps(result[0]) : undefined;
```

### GraphQL Patterns (Backend)

**Schema structure:**

```graphql
type Item {
  id: ID!
  name: String!
  description: String
  categoryId: String
  category: Category
  # ... more fields
}

type Query {
  item(id: ID!): Item
  items: [Item!]!
}

type Mutation {
  createItem(input: CreateItemInput!): Item!
  updateItem(id: ID!, input: UpdateItemInput!): Item!
  deleteItem(id: ID!): Boolean!
}
```

**Resolver structure:**

```typescript
export const resolvers = {
  Query: {
    item: async (_parent, { id }, _context) => {
      return findItemById(id);
    },
  },
  Mutation: {
    createItem: async (_parent, { input }, context) => {
      // Validate input with Zod if needed
      // Check authentication via context.auth
      return createItem(input);
    },
  },
  Item: {
    // Field resolvers for relationships
    category: async (parent, _args, context) => {
      if (!parent.categoryId) return null;
      return context.loaders.category.load(parent.categoryId);
    },
  },
};
```

**DataLoaders for N+1 prevention:**

- All relationship loading goes through DataLoaders
- Loaders are created per-request in context

```typescript
const loaders = createLoaders();
return { auth: session, fastify, loaders };
```

## Testing Standards

### Backend Testing (Vitest)

**Test structure:**

```typescript
import { describe, it, expect } from "vitest";
import {
  useDatabaseTest,
  createTestUser,
  createTestItem,
} from "../../helpers/database.js";

describe("Item Repository", () => {
  useDatabaseTest(); // Sets up test database

  describe("findItemById", () => {
    it("should return item when found", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      const { item } = await createTestItem({
        name: "Test Item",
        createdById: user.id,
      });

      const result = await findItemById(item.id);

      expect(result).toBeDefined();
      expect(result?.name).toBe("Test Item");
    });

    it("should return undefined when not found", async () => {
      const result = await findItemById("nonexistent");
      expect(result).toBeUndefined();
    });
  });
});
```

**Test organization:**

- Unit tests: `tests/unit/` - Test individual functions/modules
- Integration tests: `tests/integration/` - Test full request/response cycles
- Helpers: `tests/helpers/` - Shared test utilities and fixtures

**Run tests:**

```bash
pnpm test              # Run all tests
pnpm test:watch        # Watch mode
pnpm test:unit         # Unit tests only
pnpm test:integration  # Integration tests only
pnpm test:coverage     # With coverage report
```

### Frontend Testing (Vitest + Testing Library)

**Test structure (to be expanded):**

```typescript
import { describe, it, expect } from "vitest";
import { render, screen } from "@testing-library/react";
import { ItemCard } from "@/components/items/item-card";

describe("ItemCard", () => {
  it("should render item name", () => {
    render(<ItemCard item={mockItem} />);
    expect(screen.getByText("Test Item")).toBeInTheDocument();
  });
});
```

## Authentication

**Better Auth is used in both frontend and backend:**

**Backend setup (`auth.ts`):**

```typescript
import { betterAuth } from "better-auth";
import { drizzleAdapter } from "better-auth/adapters/drizzle";

export const auth = betterAuth({
  database: drizzleAdapter(db, { provider: "sqlite" }),
  emailAndPassword: { enabled: true },
  // ... configuration
});
```

**Backend auth in GraphQL context:**

```typescript
context: async (request): Promise<any> => {
  const session = await auth.api.getSession({
    headers: request.headers
  });
  return { auth: session, fastify, loaders };
},
```

**Frontend auth client (`lib/auth-client.ts`):**

```typescript
import { createAuthClient } from "better-auth/react";

export const authClient = createAuthClient({
  baseURL: import.meta.env.VITE_API_URL,
});

export const { useSession, signIn, signOut } = authClient;
```

**Frontend auth protection:**

```typescript
// In route files (_app/route.tsx)
export const Route = createFileRoute("/_app")({
  beforeLoad: async ({ context }) => {
    if (!context.auth.data?.session) {
      throw redirect({ to: "/login" });
    }
  },
});
```

## Brand & Design System

**Colors:**

- Primary: Emerald Green `#00B37E` or `emerald-500`
- Secondary: Deep Blue `#1C3FAA` or `blue-700`
- Surface: Light Gray `#F8F9FB` or `gray-50`
- Text: Charcoal `#2D2D2D` or `gray-800`
- Muted: `text-muted-foreground` (Tailwind class)

**Typography:**

- Display/Branding: Space Grotesk (not yet implemented)
- UI/Body: Geist Sans (system default in Tailwind config)
- Monospace: Geist Mono (for code/metadata)

**Icons:**

- Primary: Tabler Icons (`@tabler/icons-react`)
- Secondary: Lucide Icons (via shadcn/ui components)
- Consistent duotone style preferred

**Component spacing:**

- Page padding: `p-6`
- Card spacing: `space-y-6` between cards
- Form fields: `space-y-4`
- Use consistent Tailwind spacing scale (4, 6, 8, 12)

## GraphQL Client (Frontend)

**Current setup (transitioning from mock data):**

```typescript
// lib/graphql-client.ts
import { GraphQLClient } from "graphql-request";

export const graphqlClient = new GraphQLClient(
  import.meta.env.VITE_GRAPHQL_URL || "http://localhost:4000/graphql",
  {
    credentials: "include",
    headers: {
      "Content-Type": "application/json",
    },
  }
);
```

**Query pattern (to be fully implemented):**

```typescript
// hooks/items/use-item-by-id.ts
import { useQuery } from "@tanstack/react-query";
import { graphqlClient } from "@/lib/graphql-client";
import { graphql } from "@/graphql/graphql"; // Generated by graphql-codegen

const ItemByIdDocument = graphql(`
  query ItemById($id: ID!) {
    item(id: $id) {
      id
      name
      description
      # ... fields
    }
  }
`);

export function useItemById(id: string) {
  return useQuery({
    queryKey: ["item", id],
    queryFn: async () => {
      const data = await graphqlClient.request(ItemByIdDocument, { id });
      return data.item;
    },
  });
}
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

## Environment Configuration

**Backend (.env):**

```bash
NODE_ENV=development
HOST=0.0.0.0
PORT=4000
CORS_ORIGIN=http://localhost:5173
ENABLE_GRAPHIQL=true
SQLITE_PATH=./data/app.db
BETTER_AUTH_SECRET=your-secret-here
BETTER_AUTH_URL=http://localhost:4000
```

**Frontend (.env):**

```bash
VITE_API_URL=http://localhost:4000
VITE_GRAPHQL_URL=http://localhost:4000/graphql
```

## Common Patterns

### Creating a new entity page (Frontend)

1. Create route file: `src/routes/_app/_layout/entities/$id.tsx`
2. Define route with `createFileRoute`
3. Use `Route.useParams()` to get ID
4. Fetch data (currently from mock data, will use GraphQL hooks)
5. Render `EntityHeader` component
6. Render `EntityRelations` if applicable
7. Render entity-specific cards (properties, children, history)

### Creating a new repository function (Backend)

1. Add function to appropriate `repo/*.ts` file
2. Use Drizzle ORM with proper type imports
3. Return Promise with proper type (`Type | undefined` for single, `Type[]` for multiple)
4. Apply `normalizeTimestamps()` to results
5. Add GraphQL resolver if needed
6. Write unit tests in `tests/unit/`

### Adding a new UI component (Frontend)

1. Place in appropriate `components/` subdirectory
2. Use TypeScript with explicit prop types
3. Follow existing component patterns (destructured props, explicit return type)
4. Use Tailwind utilities exclusively
5. Export as named export
6. Create index.ts barrel export if needed

## Migration & Deployment

**Database migrations (Backend):**

```bash
pnpm db:generate    # Generate migration from schema changes
pnpm db:migrate     # Apply migrations
```

**Build & deploy:**

ALWAYS assume the servers are already running in dev mode.

```bash
# Backend
cd itemize-graphql
pnpm build          # Compile TypeScript
pnpm start          # Run production server

# Frontend
cd itemize-web
pnpm build          # Build with Vite
pnpm serve          # Preview production build
```

## Current Development Status

**Implemented:**

- Core data models (Items, Categories, Locations, Workspaces)
- GraphQL server with Fastify + Mercurius
- Authentication with Better Auth
- Repository layer with Drizzle ORM
- Frontend routing with TanStack Router
- UI component library (shadcn/ui + Radix UI)
- Mock data layer for frontend development
- Basic testing setup

**In Progress:**

- Full GraphQL integration (frontend currently uses mock data)
- GraphQL codegen setup
- Custom metadata fields implementation
- Tag system
- Check-in/out functionality
- History timeline

**Planned:**

- RFID/NFC tag support
- Bulk operations
- Advanced search and filtering
- Multi-user collaboration features
- File/media uploads
- Offline support

## Additional Notes

- **ES Module Syntax**: Backend uses ES modules (`.js` extensions required in imports)
- **Path Aliases**: Frontend uses `@/` for `src/`, backend uses relative paths
- **Monorepo**: Managed with pnpm workspaces
- **Code Formatting**: Prettier with default config (2-space indentation, single quotes for strings)
- **Linting**: ESLint with TypeScript plugin, unused vars prefixed with `_`
- **Git Workflow**: Feature branches, conventional commits preferred
