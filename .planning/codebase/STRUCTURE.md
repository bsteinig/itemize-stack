# Codebase Structure

**Analysis Date:** 2025-02-18

## Directory Layout

```
itemize-stack/
├── itemize-graphql/          # Node.js GraphQL backend
│   ├── src/
│   │   ├── index.ts          # Server entry point
│   │   ├── auth/             # Authentication & authorization
│   │   ├── db/               # Database schema & connection
│   │   ├── graphql/          # GraphQL schema & resolvers
│   │   ├── loaders/          # DataLoader instances
│   │   ├── repo/             # Repository (data access) layer
│   │   ├── routes/           # REST endpoints (health, metrics)
│   │   ├── services/         # Business logic (workspace transfer)
│   │   ├── validation/       # Zod validation schemas
│   │   ├── logger.ts         # Pino logging configuration
│   │   ├── metrics.ts        # Prometheus metrics
│   │   └── env.ts            # Environment variable parsing
│   ├── tests/
│   │   ├── unit/             # Unit tests
│   │   └── integration/       # Integration tests
│   ├── docker/               # Docker configuration
│   ├── drizzle/              # Database migrations
│   ├── dist/                 # Compiled JavaScript (build output)
│   ├── package.json
│   ├── tsconfig.json
│   └── vitest.config.ts
├── itemize-web/              # React frontend
│   ├── src/
│   │   ├── main.tsx          # React entry point
│   │   ├── router.tsx        # TanStack Router configuration
│   │   ├── components/       # React components
│   │   │   ├── ui/           # Base UI components (Radix)
│   │   │   ├── layout/       # Layout components
│   │   │   ├── providers/    # Context providers
│   │   │   ├── shared/       # Shared components
│   │   │   ├── workspace/    # Workspace-specific components
│   │   │   ├── items/        # Item components
│   │   │   ├── categories/   # Category components
│   │   │   ├── locations/    # Location components
│   │   │   ├── tags/         # Tag components
│   │   │   ├── search/       # Search components
│   │   │   ├── dashboard/    # Dashboard components
│   │   │   ├── bulk-add/     # Bulk add components
│   │   │   └── *
│   │   ├── routes/           # File-based route definitions
│   │   │   ├── _auth/        # Unauthenticated routes
│   │   │   ├── _app/         # Authenticated app routes
│   │   │   └── *
│   │   ├── hooks/            # Custom React hooks
│   │   │   ├── workspace/    # Workspace-related hooks
│   │   │   ├── items/        # Item-related hooks
│   │   │   ├── shared/       # Shared hooks
│   │   │   └── *
│   │   ├── data/             # GraphQL queries/mutations
│   │   │   ├── types/        # Generated GraphQL types
│   │   │   ├── fragments/    # GraphQL fragments
│   │   │   └── transformers/ # Data transformation utilities
│   │   ├── graphql/          # GraphQL client configuration
│   │   ├── lib/              # Utility libraries
│   │   │   ├── query-client.ts      # React Query configuration
│   │   │   ├── auth-client.ts       # Auth utilities
│   │   │   ├── graphql-client.ts    # GraphQL client setup
│   │   │   ├── query-keys.ts        # React Query key factory
│   │   │   └── *
│   │   ├── constants/        # Application constants
│   │   ├── types/            # TypeScript type definitions
│   │   ├── utils/            # Helper utilities
│   │   ├── styles.css        # Global styles
│   │   └── routeTree.gen.ts  # Auto-generated route tree
│   ├── public/               # Static assets
│   ├── docker/               # Docker configuration
│   ├── dist/                 # Built output (build)
│   ├── .tanstack/            # TanStack router cache
│   ├── package.json
│   ├── tsconfig.json
│   └── vite.config.ts
├── gateway/                  # Nginx reverse proxy
│   ├── nginx.conf           # Production configuration
│   ├── nginx.dev.conf       # Development configuration
│   └── README.md
├── scripts/                  # Development scripts
├── docs/                     # Documentation
├── .planning/                # GSD planning directory
├── docker-compose.*.yml      # Docker Compose configurations
├── .github/                  # GitHub configuration
└── README.md
```

## Directory Purposes

**Backend (`itemize-graphql/`):**
- Purpose: GraphQL API server, business logic, data persistence
- Contains: TypeScript server code, database schema, authentication
- Key files: `src/index.ts` (entry), `src/graphql/`, `src/repo/`

**Frontend (`itemize-web/`):**
- Purpose: React user interface, client-side state management
- Contains: React components, routing, GraphQL queries, styling
- Key files: `src/main.tsx` (entry), `src/router.tsx`, `src/routes/`

**Gateway (`gateway/`):**
- Purpose: Nginx reverse proxy, routing, TLS termination
- Contains: Nginx configuration files
- Key files: `nginx.conf` (production), `nginx.dev.conf` (development)

**Scripts (`scripts/`):**
- Purpose: Development utilities and automation
- Contains: Shell scripts for setup, testing, database operations

**Docs (`docs/`):**
- Purpose: Project documentation
- Contains: API documentation, setup guides, architecture diagrams

**Planning (`\.planning/`):**
- Purpose: GSD codebase analysis documents
- Contains: ARCHITECTURE.md, STRUCTURE.md, and other analysis files

## Key File Locations

**Entry Points:**

| File | Purpose |
|------|---------|
| `itemize-graphql/src/index.ts` | Backend server initialization, Fastify setup, GraphQL registration |
| `itemize-web/src/main.tsx` | Frontend React app initialization, provider setup, router creation |
| `itemize-web/src/router.tsx` | TanStack Router factory, context setup |
| `gateway/nginx.conf` | Nginx production routing configuration |

**Configuration:**

| File | Purpose |
|------|---------|
| `itemize-graphql/src/env.ts` | Backend environment variables (PORT, CORS_ORIGIN, DB_URL) |
| `itemize-graphql/tsconfig.json` | TypeScript configuration (module: ESM, target: ES2020) |
| `itemize-web/vite.config.ts` | Vite bundler configuration, React plugin, TanStack plugins |
| `itemize-graphql/vitest.config.ts` | Test framework configuration |
| `itemize-graphql/drizzle.config.ts` | Database migration configuration |
| `.env.example` | Template for environment variables |

**Core Backend Logic:**

| Directory | Files | Purpose |
|-----------|-------|---------|
| `src/graphql/` | `schema.ts`, `resolvers.ts` | GraphQL API definition and resolver implementations |
| `src/repo/` | `items.ts`, `workspaces.ts`, `categories.ts`, etc. | Data access layer, query builders, mutations |
| `src/loaders/` | `index.ts`, `items.ts`, `categories.ts`, etc. | DataLoader batch loaders for N+1 prevention |
| `src/db/` | `schema.ts`, `index.ts`, `normalize.ts` | Database schema (Drizzle), connection pool, utilities |
| `src/auth/` | `context.ts`, `index.ts` | Authentication context, authorization helpers |
| `src/validation/` | `schemas.ts`, `validator.ts` | Zod validation schemas for all inputs |
| `src/routes/` | `health.ts`, `metrics.ts`, `workspace-transfer.ts` | REST endpoints and HTTP handlers |

**Core Frontend Structure:**

| Directory | Files | Purpose |
|-----------|-------|---------|
| `src/components/` | `*.tsx` organized by feature | Reusable React components, UI components, layouts |
| `src/routes/` | `*.tsx` organized by feature | File-based routing definitions (TanStack Router) |
| `src/hooks/` | `use*.ts` organized by feature | Custom React hooks for data fetching and state |
| `src/lib/` | `*.ts` | Utility libraries (React Query, GraphQL client, auth) |
| `src/data/` | `types/`, `fragments/`, `transformers/` | GraphQL query definitions and data utilities |
| `src/constants/` | `*.ts` | Application constants and enumerations |
| `src/types/` | `*.ts` | TypeScript type definitions |
| `src/utils/` | `*.ts` | Helper functions and utilities |

**Testing:**

| Location | Files | Purpose |
|----------|-------|---------|
| `itemize-graphql/tests/unit/` | `*.test.ts` | Unit tests for services, loaders, validation |
| `itemize-graphql/tests/integration/` | `*.test.ts` | Integration tests for GraphQL resolvers, routes |

## Naming Conventions

**Backend Files:**

**TypeScript Files:**
- Camelcase: `loaders/items.ts`, `services/workspaceTransfer.ts`
- Exception: Database schema uses LOWERCASE_SNAKE_CASE table names
- Pattern: Feature-based naming (repo/items.ts, not repo/item-repo.ts)

**Database Schema:**
- Tables: `users`, `workspaces`, `items`, `categories` (lowercase, plural)
- Columns: `created_at`, `updated_at`, `deleted_at` (snake_case with timezone suffix)
- Foreign keys: `user_id`, `workspace_id` (snake_case + `_id`)
- Indexes: `index_items_workspace_id`, `unique_workspaces_name` (descriptive)

**GraphQL Schema:**
- Types: `User`, `Workspace`, `Item` (PascalCase)
- Queries: `user()`, `users()`, `itemsPaginated()` (camelCase)
- Mutations: `createWorkspace()`, `updateItem()`, `deleteCategory()` (camelCase, action prefix)
- Input Types: `CreateWorkspaceInput`, `UpdateItemInput` (PascalCase, `*Input` suffix)
- Enums: `ItemCondition`, `Privacy`, `WorkspaceRole` (PascalCase)

**Frontend Files:**

**Component Files:**
- Naming: `PascalCase.tsx` for components (e.g., `ItemCard.tsx`, `WorkspaceList.tsx`)
- File location pattern: Grouped by feature under `components/`

**Route Files:**
- Naming: Lowercase with hyphens for files (e.g., `dashboard.tsx`, `items-list.tsx`)
- Dynamic routes: `[$id].tsx` for URL parameters
- Layout routes: `_layout.tsx` for shared layouts
- Auth routes: `_auth.tsx` for unauthenticated sections

**Hook Files:**
- Naming: `use*.ts` pattern (e.g., `useWorkspaces.ts`, `useCreateItem.ts`)
- Organization: Grouped under `hooks/` by feature

**Utility Files:**
- Naming: Lowercase with hyphens (e.g., `date-utils.ts`, `format-helpers.ts`)
- Organization: `utils/` for general utilities, `lib/` for libraries

## Where to Add New Code

**New Feature (Backend):**
1. **GraphQL Schema**: Add query/mutation/type to `src/graphql/schema.ts`
2. **Resolver**: Add resolver function to `src/graphql/resolvers.ts`
3. **Database Layer**: Add table to `src/db/schema.ts` if needed
4. **Repository**: Create `src/repo/feature-name.ts` with data access functions
5. **Validation**: Add Zod schema to `src/validation/schemas.ts`
6. **Authorization**: Add auth check to resolver via `src/auth/context.ts` functions
7. **Loader** (if nested queries): Add to `src/loaders/index.ts` and batch function
8. **Tests**: Add tests to `tests/unit/` and `tests/integration/`

**New Feature (Frontend):**
1. **Hook**: Create `src/hooks/feature-name/use*.ts` for data fetching
2. **GraphQL Query/Mutation**: Define in hook or `src/data/`
3. **Component**: Create feature folder in `src/components/feature-name/`
   - Main component: `Feature.tsx`
   - Subcomponents: `FeatureList.tsx`, `FeatureForm.tsx`, etc.
4. **Route**: Create `src/routes/_app/_layout/feature-name.tsx` or `_app._layout/feature-name/index.tsx`
5. **Constants**: Add to `src/constants/features.ts` if needed
6. **Types**: Add to `src/types/features.ts`
7. **Styling**: Use Tailwind classes in components (no separate CSS files usually)

**New Component (Frontend):**
- Small reusable: `src/components/shared/MyComponent.tsx`
- Feature-specific: `src/components/feature-name/MyComponent.tsx`
- Base UI: `src/components/ui/MyComponent.tsx` (extends Radix UI)

**Utilities (Backend):**
- Shared helpers: `src/utils/` (not created yet, use sparingly)
- Business logic: Keep in repo or services

**Utilities (Frontend):**
- Shared functions: `src/utils/helpers.ts`
- Data transformers: `src/data/transformers/feature.ts`
- Constants: `src/constants/feature.ts`

**GraphQL Fragments (Frontend):**
- Location: `src/data/fragments/` (not currently used, but could be added)
- Pattern: Define reusable field selections for multiple queries

## Special Directories

**Database Migrations (`itemize-graphql/drizzle/`):**
- Purpose: Track schema changes and manage migrations
- Generated: Yes (created by `drizzle-kit generate`)
- Committed: Yes (migrations are source-controlled)
- Usage: Run migrations with `npm run db:migrate`

**Generated Files (`itemize-web/.tanstack/`):**
- Purpose: TanStack router code generation cache
- Generated: Yes (auto-generated on build)
- Committed: No (should be in .gitignore)
- File: `routeTree.gen.ts` - generated route definitions

**Built Output:**
- Backend: `itemize-graphql/dist/`
  - Generated: Yes (TypeScript compiled to JS)
  - Committed: No
  - Source: `src/` (TypeScript files)
- Frontend: `itemize-web/dist/`
  - Generated: Yes (Vite bundled)
  - Committed: No
  - Source: `src/` (React/TS files)

**Docker (`itemize-graphql/docker/`, `itemize-web/docker/`):**
- Purpose: Container image build configuration
- Generated: No
- Committed: Yes
- Contains: Dockerfile for each service

**Test Directories (`itemize-graphql/tests/`):**
- Purpose: Test suites organized by type
- Generated: No
- Committed: Yes
- Structure:
  - `unit/` - isolated component tests
  - `integration/` - end-to-end GraphQL tests

**Node Modules (EXCLUDED from structure):**
- Not included in version control
- Generated: Yes (`pnpm install`)
- Location: `itemize-graphql/node_modules/`, `itemize-web/node_modules/`

---

*Structure analysis: 2025-02-18*
