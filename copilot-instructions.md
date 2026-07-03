<!-- GSD:project-start source:PROJECT.md -->
## Project

**Itemize — Image Ingestion Pipeline**

Itemize is a personal inventory management app for tracking physical objects with metadata, categories, locations, and nested containment. This milestone adds an image ingestion pipeline: users photograph items (individually or in groups), and an LLM extracts structured inventory data — names, categories, metadata, locations, and parent-child relationships — for user review and one-click creation.

**Core Value:** A single photo turns into fully populated inventory entries — no manual data entry.

### Constraints

- **Architecture**: Backend-only processing — frontend uploads image, backend handles segmentation + LLM calls + item creation
- **LLM Provider**: No preference — choose based on structured output quality and vision capabilities
- **Nesting**: One level only for inferred parent-child relationships
- **Images**: Single image per ingestion session
- **Storage**: Need to introduce image storage — thumbnails/crops of segmented items persisted with entities
<!-- GSD:project-end -->

<!-- GSD:stack-start source:codebase/STACK.md -->
## Technology Stack

## Languages
- TypeScript 5.7-5.9 - Full-stack type safety across backend and frontend
- JavaScript (ES2022+) - Runtime execution
- GraphQL - Schema definition and query language
- SQL (PostgreSQL) - Database queries through Drizzle ORM
## Runtime
- Node.js v18+ (requirement specified in README)
- pnpm (primary package manager for monorepo)
- Lockfile: Present in each workspace
## Frameworks
- Fastify 5.6.1 - High-performance HTTP server
- Mercurius 16.4.0 - GraphQL server adapter for Fastify
- Better Auth 1.3.34 - Authentication framework
- React 19.0.0 - UI framework
- Vite 7.1.7 - Build tool and dev server
- TanStack libraries:
- Tailwind CSS 4.0.6 - Utility-first CSS framework
- Radix UI 1.4.3 - Unstyled, accessible component primitives
- Drizzle ORM 0.44.6 - TypeScript SQL query builder
- PostgreSQL 16 Alpine - Relational database
- Vitest 3.2.4 (backend) / 3.0.5 (frontend) - Test runner
- Testing Library - Component and DOM testing
- TypeScript 5.7-5.9 - Type checking and transpilation
- ESLint 9.37.0 - Code linting
- Prettier 3.6.2 - Code formatting
- tsx 4.20.6 - TypeScript execution for Node.js
## Key Dependencies
- pg 8.13.1 - PostgreSQL client library
- drizzle-orm 0.44.6 - SQL query builder with TypeScript types
- fastify 5.6.1 - HTTP server foundation
- mercurius 16.4.0 - GraphQL execution
- better-auth 1.3.34 - Authentication system
- graphql 16.11.0 - GraphQL core library
- zod 4.1.12 - Schema validation and runtime type checking
- prom-client 15.1.3 - Prometheus metrics collection
- pino 10.0.0 - Structured JSON logging
- @fastify/cors 11.1.0 - CORS handling
- @fastify/helmet 13.0.2 - Security headers
- @fastify/jwt 10.0.0 - JWT integration
- @fastify/multipart 9.3.0 - File upload handling
- @fastify/under-pressure 9.0.3 - Backpressure handling and health checks
- dataloader 2.2.3 - GraphQL N+1 query prevention
- uuid 13.0.0 - UUID generation
- archiver 7.0.1 - ZIP file creation for workspace export
- yauzl 3.2.0 - ZIP file parsing for workspace import
- @radix-ui/* - Accessible component primitives (18 packages)
- @iconify/react 6.0.2 - Icon library with CDN loading
- @emoji-mart/react 1.1.1 - Emoji picker component
- sonner 2.0.7 - Toast notifications
- recharts 2.15.4 - Charts and data visualization
- date-fns 4.1.0 - Date utilities
- next-themes 0.4.6 - Theme provider
- clsx 2.1.1 - Conditional className utility
- color 5.0.2 - Color manipulation
- frimousse 0.3.0 - Custom utility
- graphql-request 7.3.1 - GraphQL HTTP client
- better-auth 1.3.28 - Client-side auth (same as backend)
- @graphql-typed-document-node/core 3.2.0 - TypeScript-typed GraphQL documents
- @dnd-kit/* - Modular drag-and-drop library (6 packages)
- zod 4.1.12 - Schema validation (shared across stack)
- vaul 1.1.2 - Drawer component
- tw-animate-css 1.3.6 - CSS animations for Tailwind
- use-debounce 10.1.0 - Debounce hook
- class-variance-authority 0.7.1 - Component variant management
- tailwind-merge 3.0.2 - Merge Tailwind classes intelligently
- cmdk 1.1.1 - Command menu / spotlight
## Configuration
- Backend configuration: `itemize-graphql/src/env.ts`
- Frontend environment: Vite environment variables
- Example environment: `.env.example` at repository root
- Backend TypeScript: `itemize-graphql/tsconfig.json`
- Frontend TypeScript: `itemize-web/tsconfig.json`
- Frontend Vite: `itemize-web/vite.config.ts`
- Backend Vitest: `itemize-graphql/vitest.config.ts`
## Platform Requirements
- Node.js v18 or higher
- pnpm (recommended over npm/yarn)
- Docker (for PostgreSQL container via docker-compose)
- nginx (for local proxy via dev.sh script)
- Node.js v18+ runtime
- PostgreSQL 16+ database
- Docker container runtime (containerized deployment)
- Traefik reverse proxy (TLS termination and routing)
- Container-based: Docker images published to ghcr.io
- Orchestration: Docker Compose (single-machine) or Kubernetes (scalable)
- Public domain: itemize.oceanus.sh (with Traefik + Cloudflare DNS)
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

## Naming Patterns
- TypeScript files: `kebab-case.ts` (e.g., `item-history.ts`, `workspace-members.ts`)
- Component files: `PascalCase.tsx` (e.g., `AlertDialog.tsx`, `SearchableEntitySelect.tsx`)
- React hooks: `use-kebab-case.ts` (e.g., `use-current-workspace.ts`, `use-create-workspace.ts`)
- Index files: `index.ts` for re-exporting modules (e.g., `src/hooks/workspace/index.ts`)
- camelCase for all function names: `createItem()`, `findItemById()`, `requireAuth()`
- Database repository functions follow pattern: `find*()`, `create*()`, `update*()`, `delete*()`, `restore*()`
- Utility functions are standalone: `cn()`, `createInitials()`, `hashPassword()`
- React hooks start with `use` prefix: `useCurrentWorkspace()`, `useSearch()`
- Components export as named exports, functions are declared as functions: `function AlertDialog()`
- Test helpers use `camelCase`: `createTestUser()`, `createTestWorkspace()`, `useDatabaseTest()`
- Unused variables prefixed with underscore: `_` or `_variableName`
- Constants in regular camelCase: `pinoConfig`, `queryClient`
- Database/schema imports use PascalCase: `type Item`, `type NewItem`
- Interface names: PascalCase, no prefix (e.g., `interface Item`, `interface AuthSession`, `interface ItemFilters`)
- Generic types in camelCase on usage: `Promise<Item>`, `Record<string, string>`
- Type aliases exported with `type` keyword: `export type ItemFilters = { ... }`
- Component prop types derived from React generics: `React.ComponentProps<typeof AlertDialogPrimitive.Root>`
## Code Style
- **Backend (itemize-graphql):**
- **Frontend (itemize-web):**
- ESLint with TypeScript ESLint parser
- Backend: `eslint.config.js` uses @eslint/js, @typescript-eslint plugins
- Frontend: Additional eslint-plugin-react, eslint-plugin-react-hooks, eslint-plugin-react-refresh
- Key rules:
- Backend (`itemize-graphql/tsconfig.json`):
- Frontend (`itemize-web/src`) follows similar strict config
## Import Organization
- Frontend uses `@/` alias: `@/utils`, `@/components/ui`, `@/hooks`, `@/types`, `@/graphql`, `@/lib`
- Frontend queries: `@/graphql` for GraphQL operations
- Backend uses relative paths with `.js` extensions: `./src/auth/index.js`, `../repo/items.js`
## Error Handling
- Errors thrown as `Error` or `new Error(message)` with descriptive messages
- Error messages follow pattern: "Action failed" or "Validation failed"
- Examples from codebase:
- Try-catch blocks used for critical operations: `try { await operation() } catch { logger.error() }`
- Async functions don't require explicit error throws; GraphQL/Fastify handle error propagation
- No explicit error throwing; assume operations succeed or return undefined/empty array
- Example: `await findItemById(id)` returns `undefined` if not found, no throw
- This delegates validation to resolver layer
- Guard functions throw immediately: `requireAuth()`, `requireWorkspaceMembership()`
- Guards are called at resolver entry points before database operations
- Example from `src/auth/context.ts`:
## Logging
- Uses `fastify.log` and `request.log` from Fastify request context
- Log levels configured via `LOG_LEVEL` env var (default: info)
- Pretty-print in development, JSON in production (pino-pretty)
- Log format uses object notation: `logger.info({ userId, action }, 'Action message')`
- Example from `src/index.ts`:
- Metrics logging for observability: operation counters and duration histograms
- Don't log directly to console; use `fastify.log` or `request.log`
- Use console methods directly (no structured logging)
- Not heavily logged in UI code; errors handled via Toast notifications
- GraphQL DevTools available in dev mode for query inspection
## Comments
- Document non-obvious logic or algorithms
- Explain WHY, not WHAT (code shows what)
- Mark important security or performance considerations
- Document breaking changes or migration notes
- Used for public functions and exports
- Example from `tests/helpers/database.ts`:
- Include param types and return type descriptions for complex functions
## Function Design
- Resolver functions and repository functions can be longer for multi-step operations
- Utility functions kept concise: `cn()` is 3 lines, `createInitials()` is 9 lines
- Use object destructuring for functions with multiple parameters
- TypeScript enforces parameter types; no type comments needed
- Optional parameters with `?` and defaults in signature
- Example: `function createTag({ id, name, color, workspaceId }: TagInput)`
- Explicit return statements used
- No implicit `undefined` returns; return or throw
- Promise-based for async: `async function name(): Promise<Type>`
- GraphQL resolvers return the resolved value directly; error handling is automatic
- Used for setup/teardown in tests: `beforeAll()`, `afterAll()`
- Cleanup functions don't return values: `teardownTestDb(): void`
## Module Design
- Mix of named and default exports
- Most modules use named exports for functions
- Example from `src/auth/context.ts`:
- Index files re-export for convenience
- Example `src/loaders/index.ts` exports all loader functions
- Frontend hooks use barrel files: `src/hooks/workspace/index.ts`
- Creates convenient import paths: `import { useWorkspace } from '@/hooks/workspace'`
- Backend: `src/repo/` contains all data access functions
- Backend: `src/auth/` contains auth logic
- Backend: `src/loaders/` contains DataLoader instances
- Frontend: `src/components/ui/` contains UI primitives
- Frontend: `src/hooks/` organized by domain (workspace, items, tags, etc.)
- Frontend: `src/types/` contains domain types
- Frontend: `src/lib/` contains utilities and clients
- Frontend: `src/utils/` contains pure utility functions
## Validation
- Validation schemas defined close to where they're used
- GraphQL resolvers validate input before database operations
- Example: `validate()` function in backend validates resolver inputs
- Frontend uses Zod with TanStack Form for form validation
- Schemas describe expected data shape
- Validation errors thrown before database calls
- TypeScript inference from schemas where possible
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

## Pattern Overview
- **API-first design**: All backend functionality exposed via GraphQL
- **Request-scoped data loaders**: Prevents N+1 query problems using DataLoader per request
- **Role-based access control**: Workspace membership with admin/member/viewer roles
- **Soft deletes**: Entities marked as deleted rather than removed from database
- **Per-request context**: Loaders and auth state created fresh for each GraphQL request
## Layers
- Purpose: User interface and client-side state management
- Location: `itemize-web/src/`
- Contains: React components, routing logic, GraphQL queries/mutations, React Query hooks
- Depends on: GraphQL API, TanStack Router, React Query, Radix UI
- Used by: Browser clients
- Purpose: Unified API gateway for all client requests
- Location: `itemize-graphql/src/graphql/`
- Contains: Schema definitions (`schema.ts`), resolver functions (`resolvers.ts`)
- Depends on: Repository layer, Loaders, Auth context
- Used by: Frontend clients, internal services
- Purpose: Data access and business logic for database operations
- Location: `itemize-graphql/src/repo/`
- Contains: Functions like `findItemById()`, `createWorkspace()`, bulk operations
- Depends on: Drizzle ORM, Database schema
- Used by: GraphQL resolvers, Services
- Purpose: Batch query optimization to prevent N+1 problems
- Location: `itemize-graphql/src/loaders/`
- Contains: DataLoader instances for relationships (items by user, categories, etc.)
- Depends on: Repository layer
- Used by: GraphQL resolvers for nested field resolution
- Purpose: Database schema and connection management
- Location: `itemize-graphql/src/db/`
- Contains: Schema definitions (`schema.ts`), Drizzle ORM configuration
- Depends on: PostgreSQL (via Drizzle)
- Used by: Repository layer
- Purpose: Session management and authorization
- Location: `itemize-graphql/src/auth/`
- Contains: Better Auth integration, context helpers (`context.ts`)
- Depends on: Auth library (better-auth)
- Used by: GraphQL context, Authorization utilities
- Purpose: REST endpoints and HTTP routes
- Location: `itemize-graphql/src/routes/`
- Contains: Health checks (`health.ts`), metrics (`metrics.ts`), workspace transfer routes
- Depends on: Fastify server
- Used by: Fastify server
- Purpose: Input validation using Zod schemas
- Location: `itemize-graphql/src/validation/`
- Contains: Zod schemas for all input types
- Depends on: Zod library
- Used by: GraphQL resolvers
- Purpose: Request routing (TLS termination handled by Traefik)
- Location: Traefik labels in `docker-compose.prod.yml` (prod, unified container); `gateway/nginx.dev.conf` (dev proxy)
- Contains: Path-based routing rules for API vs SPA
- Depends on: Traefik (prod) / nginx (dev)
- Used by: External clients
## Data Flow
- No subscriptions implemented - polling via React Query (default 5-10 minute intervals)
- Item history tracks all changes for audit trail
- Frontend: React Query for server state, useState/context for UI state
- Backend: No state - stateless GraphQL resolvers
## Key Abstractions
- Purpose: Shared request-level data available to all resolvers
- Examples: `itemize-graphql/src/auth/context.ts`
- Pattern: Context object passed through all resolver calls containing:
- Purpose: Encapsulate all database queries and mutations
- Examples: `findItemsByWorkspaceId()`, `createItem()`, `deleteItemsBulk()`
- Pattern: Functions that handle:
- Purpose: Batch loading to prevent N+1 queries
- Examples: `itemsByUserId`, `categoriesByWorkspaceId`
- Pattern: DataLoader wraps batch function that:
- Purpose: Frontend data fetching and synchronization
- Examples: `useActiveWorkspaces()`, `useCreateWorkspace()`
- Pattern: 
- Purpose: Type definitions and API contract
- Location: `itemize-graphql/src/graphql/schema.ts`
- Pattern: SDL (Schema Definition Language) with:
## Entry Points
- Location: `itemize-graphql/src/index.ts`
- Triggers: `npm run dev` (dev) or `node dist/index.js` (production)
- Responsibilities:
- Location: `itemize-web/src/main.tsx`
- Triggers: `npm run dev` (Vite dev server)
- Responsibilities:
- Location: `itemize-web/src/router.tsx`
- Triggers: Route navigation
- Responsibilities:
- Location: `gateway/nginx.dev.conf` (dev proxy only)
- Triggers: `./scripts/dev-proxy.sh start`
- Responsibilities:
## Error Handling
- Drizzle ORM throws on constraint violations, connection errors
- Caught in repo functions and re-thrown or handled
- Functions in `auth/context.ts` throw with message:
- Resolvers call these functions, errors bubble to GraphQL layer
- Zod schemas validate input, throw `ZodError` on failure
- Resolver wraps validation call and formats for GraphQL response
- Mercurius catches all resolver errors
- Formats as GraphQL error response with message and error code
- Logs to Pino logger with request context
- React Query catches fetch errors, stores in `error` state
- Components check `error` and render error UI
- Toast notifications show user-friendly messages
## Cross-Cutting Concerns
- Backend: Pino logger configured in `src/logger.ts`
- Frontend: Console logging in development (via React Query DevTools)
- Backend: Zod schemas in `src/validation/schemas.ts` validate all mutations
- Frontend: React Form (TanStack) validates form input before submission
- Backend: Better Auth handles session/JWT, endpoint `/api/auth/*`
- Frontend: `AuthProvider` context from `components/providers/` manages auth state
- All entity types support soft deletes:
- Backend: Repository functions support limit/offset pagination
- Frontend: Hooks like `useItemsPaginated()` manage pagination state
- Endpoints: `/metrics` returns Prometheus-formatted metrics
- Tracked:
- Used for monitoring and debugging
<!-- GSD:architecture-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->



<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
