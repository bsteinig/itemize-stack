# Technology Stack

**Analysis Date:** 2025-02-17

## Languages

**Primary:**
- TypeScript 5.7-5.9 - Full-stack type safety across backend and frontend
- JavaScript (ES2022+) - Runtime execution

**Supporting:**
- GraphQL - Schema definition and query language
- SQL (PostgreSQL) - Database queries through Drizzle ORM

## Runtime

**Environment:**
- Node.js v18+ (requirement specified in README)

**Package Manager:**
- pnpm (primary package manager for monorepo)
- Lockfile: Present in each workspace

## Frameworks

**Backend:**
- Fastify 5.6.1 - High-performance HTTP server
  - Location: `itemize-graphql/src/index.ts`
  - Used for request handling, middleware, and GraphQL integration

- Mercurius 16.4.0 - GraphQL server adapter for Fastify
  - Location: `itemize-graphql/src/graphql/`
  - Provides GraphQL execution, schema validation, and operation hooks

- Better Auth 1.3.34 - Authentication framework
  - Location: `itemize-graphql/src/auth.ts`
  - Handles user authentication, session management, JWT tokens
  - Database adapter: Drizzle ORM with PostgreSQL

**Frontend:**
- React 19.0.0 - UI framework
  - Location: `itemize-web/src/`
  - Components: `itemize-web/src/components/`

- Vite 7.1.7 - Build tool and dev server
  - Location: `itemize-web/vite.config.ts`
  - Configured with code-splitting, lazy loading, asset optimization

- TanStack libraries:
  - TanStack Router 1.132.0 - Client-side routing
    - Location: `itemize-web/src/router.tsx`
  - TanStack React Query 5.90.5 - Data fetching and caching
    - Location: `itemize-web/src/lib/query-client.ts`
  - TanStack React Table 8.21.3 - Data table primitives
  - TanStack React Form 1.23.7 - Form state management

- Tailwind CSS 4.0.6 - Utility-first CSS framework
  - Configured with @tailwindcss/vite plugin
  - Location: `itemize-web/src/styles.css`

- Radix UI 1.4.3 - Unstyled, accessible component primitives
  - Location: `itemize-web/src/components/ui/`
  - Provides: buttons, dialogs, dropdowns, selects, tabs, tooltips, etc.

**Database:**
- Drizzle ORM 0.44.6 - TypeScript SQL query builder
  - Location: `itemize-graphql/src/db/`
  - Database: PostgreSQL 16 Alpine
  - Configuration: `itemize-graphql/drizzle.config.ts`
  - Migrations: Drizzle Kit 0.31.5

- PostgreSQL 16 Alpine - Relational database
  - Docker image: postgres:16-alpine
  - Connection via node-postgres (pg 8.13.1)

**Testing:**
- Vitest 3.2.4 (backend) / 3.0.5 (frontend) - Test runner
  - Configuration: `itemize-graphql/vitest.config.ts`
  - Environment: Node (backend), jsdom (frontend)
  - Globals: true, isolated test environments

- Testing Library - Component and DOM testing
  - @testing-library/react 16.2.0 (frontend)
  - @testing-library/dom 10.4.0

**Build & Dev Tools:**
- TypeScript 5.7-5.9 - Type checking and transpilation
- ESLint 9.37.0 - Code linting
- Prettier 3.6.2 - Code formatting
- tsx 4.20.6 - TypeScript execution for Node.js

## Key Dependencies

**Critical Backend:**
- pg 8.13.1 - PostgreSQL client library
- drizzle-orm 0.44.6 - SQL query builder with TypeScript types
- fastify 5.6.1 - HTTP server foundation
- mercurius 16.4.0 - GraphQL execution
- better-auth 1.3.34 - Authentication system
- graphql 16.11.0 - GraphQL core library
- zod 4.1.12 - Schema validation and runtime type checking

**Infrastructure (Backend):**
- prom-client 15.1.3 - Prometheus metrics collection
  - Location: `itemize-graphql/src/metrics.ts`
  - Metrics: HTTP request counts/duration, GraphQL operation counts/duration

- pino 10.0.0 - Structured JSON logging
  - Location: `itemize-graphql/src/logger.ts`
  - Pretty-print in development, JSON in production

- @fastify/cors 11.1.0 - CORS handling
- @fastify/helmet 13.0.2 - Security headers
- @fastify/jwt 10.0.0 - JWT integration
- @fastify/multipart 9.3.0 - File upload handling
  - Used for workspace import/export: `itemize-graphql/src/routes/workspace-transfer.ts`
- @fastify/under-pressure 9.0.3 - Backpressure handling and health checks

**Data Loading & Optimization:**
- dataloader 2.2.3 - GraphQL N+1 query prevention
  - Location: `itemize-graphql/src/loaders/`
  - Batches database queries across GraphQL request

- uuid 13.0.0 - UUID generation
- archiver 7.0.1 - ZIP file creation for workspace export
- yauzl 3.2.0 - ZIP file parsing for workspace import

**Frontend UI:**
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

**Frontend Data & State:**
- graphql-request 7.3.1 - GraphQL HTTP client
  - Location: `itemize-web/src/lib/graphql-client.ts`
  - Uses graphql-request for simplicity over Apollo/Urql
- better-auth 1.3.28 - Client-side auth (same as backend)
- @graphql-typed-document-node/core 3.2.0 - TypeScript-typed GraphQL documents

**Frontend Drag & Drop:**
- @dnd-kit/* - Modular drag-and-drop library (6 packages)
  - Replaces React Beautiful DnD in modern applications

**Validation:**
- zod 4.1.12 - Schema validation (shared across stack)

**Accessibility & Polish:**
- vaul 1.1.2 - Drawer component
- tw-animate-css 1.3.6 - CSS animations for Tailwind
- use-debounce 10.1.0 - Debounce hook
- class-variance-authority 0.7.1 - Component variant management
- tailwind-merge 3.0.2 - Merge Tailwind classes intelligently
- cmdk 1.1.1 - Command menu / spotlight

## Configuration

**Environment:**
- Backend configuration: `itemize-graphql/src/env.ts`
  - Runtime validation with Zod schema
  - Required: BETTER_AUTH_SECRET (min 32 chars)
  - Optional: DATABASE_URL, PORT, HOST, LOG_LEVEL, CORS_ORIGIN, ENABLE_GRAPHIQL

- Frontend environment: Vite environment variables
  - Optional: VITE_GRAPHQL_URL (defaults to window.location.origin/graphql)

- Example environment: `.env.example` at repository root
  - Shows PostgreSQL credentials template
  - Shows Better Auth secret requirement
  - Shows optional gateway port and backend settings

**Build Configuration:**
- Backend TypeScript: `itemize-graphql/tsconfig.json`
  - Target: ES2022
  - Strict mode enabled
  - Module: ES2022 (ESM)
  - Source maps and declaration files enabled

- Frontend TypeScript: `itemize-web/tsconfig.json`
  - Target: ES2022
  - JSX: react-jsx
  - Module: ESNext
  - Path alias: `@/*` → `./src/*`
  - Type checking for Vite client and DOM
  - GraphQL SP plugin for enhanced GraphQL support

- Frontend Vite: `itemize-web/vite.config.ts`
  - Plugins: Vite React, Tailwind CSS, TanStack Router, bundle visualizer
  - Code splitting: Separate chunks for React, TanStack, Radix UI, GraphQL, charts, date-fns, DnD
  - Manual chunk strategy for optimal caching and load performance

- Backend Vitest: `itemize-graphql/vitest.config.ts`
  - File parallelism: false (prevent port conflicts in integration tests)
  - Test sequence: concurrent false (isolated execution)
  - Coverage providers: v8 with HTML reporting
  - Isolated test environments

## Platform Requirements

**Development:**
- Node.js v18 or higher
- pnpm (recommended over npm/yarn)
- Docker (for PostgreSQL container via docker-compose)
- nginx (for local proxy via dev.sh script)

**Production:**
- Node.js v18+ runtime
- PostgreSQL 16+ database
- Docker container runtime (containerized deployment)
- nginx reverse proxy (gateway)
- Traefik reverse proxy (TLS termination and routing)

**Deployment Targets:**
- Container-based: Docker images published to ghcr.io
  - `ghcr.io/bsteinig/itemize-graphql:latest`
  - `ghcr.io/bsteinig/itemize-web:latest`
- Orchestration: Docker Compose (single-machine) or Kubernetes (scalable)
- Public domain: itemize.oceanus.sh (with Traefik + Cloudflare DNS)

---

*Stack analysis: 2025-02-17*
