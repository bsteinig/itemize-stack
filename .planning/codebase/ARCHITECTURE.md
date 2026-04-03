# Architecture

**Analysis Date:** 2025-02-18

## Pattern Overview

**Overall:** Monorepo with separate Node.js/GraphQL backend and React frontend, connected through a GraphQL API layer. The backend uses Fastify with Mercurius (GraphQL server) and is fronted by an Nginx gateway. The frontend is a React SPA built with Vite and TanStack Router.

**Key Characteristics:**
- **API-first design**: All backend functionality exposed via GraphQL
- **Request-scoped data loaders**: Prevents N+1 query problems using DataLoader per request
- **Role-based access control**: Workspace membership with admin/member/viewer roles
- **Soft deletes**: Entities marked as deleted rather than removed from database
- **Per-request context**: Loaders and auth state created fresh for each GraphQL request

## Layers

**Frontend (React):**
- Purpose: User interface and client-side state management
- Location: `itemize-web/src/`
- Contains: React components, routing logic, GraphQL queries/mutations, React Query hooks
- Depends on: GraphQL API, TanStack Router, React Query, Radix UI
- Used by: Browser clients

**GraphQL API (Mercurius):**
- Purpose: Unified API gateway for all client requests
- Location: `itemize-graphql/src/graphql/`
- Contains: Schema definitions (`schema.ts`), resolver functions (`resolvers.ts`)
- Depends on: Repository layer, Loaders, Auth context
- Used by: Frontend clients, internal services

**Repository Layer:**
- Purpose: Data access and business logic for database operations
- Location: `itemize-graphql/src/repo/`
- Contains: Functions like `findItemById()`, `createWorkspace()`, bulk operations
- Depends on: Drizzle ORM, Database schema
- Used by: GraphQL resolvers, Services

**Data Loader Layer:**
- Purpose: Batch query optimization to prevent N+1 problems
- Location: `itemize-graphql/src/loaders/`
- Contains: DataLoader instances for relationships (items by user, categories, etc.)
- Depends on: Repository layer
- Used by: GraphQL resolvers for nested field resolution

**Database Layer:**
- Purpose: Database schema and connection management
- Location: `itemize-graphql/src/db/`
- Contains: Schema definitions (`schema.ts`), Drizzle ORM configuration
- Depends on: PostgreSQL (via Drizzle)
- Used by: Repository layer

**Authentication Layer:**
- Purpose: Session management and authorization
- Location: `itemize-graphql/src/auth/`
- Contains: Better Auth integration, context helpers (`context.ts`)
- Depends on: Auth library (better-auth)
- Used by: GraphQL context, Authorization utilities

**Routes Layer:**
- Purpose: REST endpoints and HTTP routes
- Location: `itemize-graphql/src/routes/`
- Contains: Health checks (`health.ts`), metrics (`metrics.ts`), workspace transfer routes
- Depends on: Fastify server
- Used by: Fastify server

**Validation Layer:**
- Purpose: Input validation using Zod schemas
- Location: `itemize-graphql/src/validation/`
- Contains: Zod schemas for all input types
- Depends on: Zod library
- Used by: GraphQL resolvers

**Nginx Gateway:**
- Purpose: Request routing, proxying, and TLS termination
- Location: `gateway/`
- Contains: Nginx configuration files
- Depends on: Docker
- Used by: External clients

## Data Flow

**Query Execution Flow (Frontend to Database):**

1. User interacts with React component
2. Component calls GraphQL query via `graphqlClient.request()` (from hook like `useActiveWorkspaces()`)
3. Request sent to `https://api.itemize.local/graphql` (routed through Nginx)
4. Nginx routes to `itemize-graphql:4000/graphql`
5. Fastify receives request and creates GraphQL context:
   - Extracts session from Better Auth
   - Creates fresh DataLoader instances via `createLoaders()`
   - Passes to Mercurius resolver
6. Resolver imports repo functions from `itemize-graphql/src/repo/`
7. Repo function queries database via Drizzle ORM
8. Results returned and potentially resolved through nested DataLoaders
9. Response serialized and returned to client
10. TanStack React Query caches result in `queryClient`

**Mutation Execution Flow (Frontend to Database):**

1. User submits form via React hook (e.g., `useCreateWorkspace()`)
2. Hook calls GraphQL mutation
3. GraphQL resolver validates input using Zod schemas from `validation/schemas.ts`
4. Authorization checked in resolver (e.g., `requireWorkspaceMembership()`)
5. Repo function executes database operation (INSERT/UPDATE/DELETE)
6. If item deleted, `deleted` flag set to `true` (soft delete)
7. Optional: Item history recorded via `recordItemCreation()`, `recordItemUpdate()`, etc.
8. Result returned to client
9. React Query invalidates relevant cache keys to trigger refetch

**Real-time Updates:**
- No subscriptions implemented - polling via React Query (default 5-10 minute intervals)
- Item history tracks all changes for audit trail

**State Management:**
- Frontend: React Query for server state, useState/context for UI state
- Backend: No state - stateless GraphQL resolvers

## Key Abstractions

**Context (GraphQL Context):**
- Purpose: Shared request-level data available to all resolvers
- Examples: `itemize-graphql/src/auth/context.ts`
- Pattern: Context object passed through all resolver calls containing:
  - `auth`: Better Auth session and user info
  - `loaders`: DataLoader instances for relationship batching
  - `fastify`: Server instance for logging

**Repository Functions:**
- Purpose: Encapsulate all database queries and mutations
- Examples: `findItemsByWorkspaceId()`, `createItem()`, `deleteItemsBulk()`
- Pattern: Functions that handle:
  - Query construction using Drizzle ORM
  - Timestamp normalization (`normalizeTimestamps()`)
  - Filtering and pagination
  - Soft delete logic

**Loaders:**
- Purpose: Batch loading to prevent N+1 queries
- Examples: `itemsByUserId`, `categoriesByWorkspaceId`
- Pattern: DataLoader wraps batch function that:
  - Fetches all IDs in single query
  - Groups results by ID
  - Returns in requested order

**React Query Hooks:**
- Purpose: Frontend data fetching and synchronization
- Examples: `useActiveWorkspaces()`, `useCreateWorkspace()`
- Pattern: 
  - Hooks use GraphQL query/mutation
  - Return query state (data, isLoading, error)
  - Invalidate relevant query keys after mutations

**GraphQL Schema:**
- Purpose: Type definitions and API contract
- Location: `itemize-graphql/src/graphql/schema.ts`
- Pattern: SDL (Schema Definition Language) with:
  - Input types for mutations
  - Return types for queries/mutations
  - Query and Mutation root types

## Entry Points

**Backend Server:**
- Location: `itemize-graphql/src/index.ts`
- Triggers: `npm run dev` (dev) or `node dist/index.js` (production)
- Responsibilities:
  - Creates Fastify instance
  - Registers security middleware (helmet, CORS, under-pressure)
  - Registers Mercurius GraphQL plugin
  - Sets up request/response hooks for metrics
  - Registers auth routes (`/api/auth/*`)
  - Registers health check, metrics routes
  - Starts HTTP server on port 4000

**Frontend App:**
- Location: `itemize-web/src/main.tsx`
- Triggers: `npm run dev` (Vite dev server)
- Responsibilities:
  - Initializes React Query client
  - Creates TanStack Router instance
  - Providers theme, auth, toast context
  - Mounts React app to DOM

**Frontend Router:**
- Location: `itemize-web/src/router.tsx`
- Triggers: Route navigation
- Responsibilities:
  - Creates router with route tree (`routeTree.gen.ts`)
  - Sets up default pending/error components
  - Initializes auth context for each navigation

**Nginx Gateway:**
- Location: `gateway/nginx.conf` and `gateway/nginx.dev.conf`
- Triggers: Docker container startup
- Responsibilities:
  - Routes `/graphql` to backend (`itemize-graphql:4000`)
  - Routes other paths to frontend (`itemize-web:80`)
  - Handles TLS termination
  - Manages CORS headers
  - Sets file upload limit to 100MB

## Error Handling

**Strategy:** Errors propagate from database up through layers, caught at resolver level, then formatted as GraphQL errors.

**Patterns:**

**Database Errors:**
- Drizzle ORM throws on constraint violations, connection errors
- Caught in repo functions and re-thrown or handled

**Authorization Errors:**
- Functions in `auth/context.ts` throw with message:
  - `"Authentication required"` - no session
  - `"You do not have permission to access this resource"` - ownership check failed
  - `"You do not have access to this workspace"` - membership check failed
- Resolvers call these functions, errors bubble to GraphQL layer

**Validation Errors:**
- Zod schemas validate input, throw `ZodError` on failure
- Resolver wraps validation call and formats for GraphQL response

**GraphQL Errors:**
- Mercurius catches all resolver errors
- Formats as GraphQL error response with message and error code
- Logs to Pino logger with request context

**Frontend Error Handling:**
- React Query catches fetch errors, stores in `error` state
- Components check `error` and render error UI
- Toast notifications show user-friendly messages

## Cross-Cutting Concerns

**Logging:** 
- Backend: Pino logger configured in `src/logger.ts`
  - Logs HTTP requests (method, URL, status, duration)
  - Logs GraphQL operations (operation name, type, fields, duration, auth status)
  - Logs application events (startup, shutdown, errors)
  - Output to stdout in development, JSON format in production
- Frontend: Console logging in development (via React Query DevTools)

**Validation:** 
- Backend: Zod schemas in `src/validation/schemas.ts` validate all mutations
  - `createWorkspaceInputSchema`, `createItemInputSchema`, etc.
  - Enforced in resolver before database operation
- Frontend: React Form (TanStack) validates form input before submission
  - Client-side validation for UX
  - Server validation for security

**Authentication:** 
- Backend: Better Auth handles session/JWT, endpoint `/api/auth/*`
- Frontend: `AuthProvider` context from `components/providers/` manages auth state
  - Calls `getSession()` on app load
  - Stores session in context
  - Guards protected routes

**Soft Deletes:**
- All entity types support soft deletes:
  - Items, Categories, Locations, Tags, Workspaces
  - Records have `deleted: boolean` field
  - Queries filter `WHERE deleted = false`
  - Restore functions set `deleted = false`
  - Special `deletedItems()`, `deletedCategories()` queries for recovery

**Pagination:**
- Backend: Repository functions support limit/offset pagination
  - `findItemsByWorkspaceIdPaginated()` returns `{ items, totalCount }`
  - Queries use LIMIT/OFFSET
  - Default limit 50, max 1000
- Frontend: Hooks like `useItemsPaginated()` manage pagination state

**Metrics:**
- Endpoints: `/metrics` returns Prometheus-formatted metrics
- Tracked:
  - `graphql_operation_counter` - operations per name/type/status
  - `graphql_operation_duration` - operation execution time
  - `http_request_counter` - HTTP requests per method/route/status
  - `http_request_duration` - HTTP request latency
- Used for monitoring and debugging

---

*Architecture analysis: 2025-02-18*
