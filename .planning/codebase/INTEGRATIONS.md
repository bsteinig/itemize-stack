# External Integrations

**Analysis Date:** 2025-02-17

## APIs & External Services

**None detected** - This is a self-contained application with no third-party API integrations (no Stripe, payment processors, external SaaS, etc.).

## Data Storage

**Databases:**
- PostgreSQL 16 Alpine
  - Connection: `DATABASE_URL` environment variable
  - Default: `postgresql://itemize:itemize@localhost:5432/itemize`
  - Client: node-postgres (pg 8.13.1)
  - ORM: Drizzle ORM 0.44.6
  - Schema: `itemize-graphql/src/db/schema.ts`
  - Migration tool: Drizzle Kit 0.31.5

**File Storage:**
- Local filesystem only
  - No S3, GCS, or cloud storage integration
  - Workspace data can be exported/imported as ZIP files to local filesystem
  - Export location: `itemize-graphql/src/routes/workspace-transfer.ts` (generates streaming ZIP response)

**Caching:**
- No dedicated cache layer (Redis, Memcached)
- DataLoader batching for GraphQL N+1 prevention: `itemize-graphql/src/loaders/`

## Authentication & Identity

**Auth Provider:**
- Better Auth 1.3.34 (self-hosted, built-in)
  - Implementation: Email and password authentication
  - Database adapter: Drizzle ORM + PostgreSQL
  - Location: `itemize-graphql/src/auth.ts`
  
**Auth Infrastructure:**
- Tables: `itemize-graphql/src/db/schema.ts` (lines 22-75)
  - `users` - User accounts
  - `session` - Active sessions and tokens
  - `account` - Third-party provider accounts (prepared for OAuth)
  - `verification` - Email verification tokens
  - `apiKeys` - API keys for programmatic access

**Auth Flow:**
- Backend: Fastify route `/api/auth/*` handles all auth requests
  - Location: `itemize-graphql/src/index.ts` (lines 86-122)
  - Converts Fastify requests to Fetch API format for Better Auth handler
  - Returns authentication responses with headers/cookies
  
- Frontend: Better Auth client library
  - Location: `itemize-web/src/` (integrated with providers)
  - Session management: Cookie-based with credentials: 'include'
  - GraphQL client: Includes session cookies in all requests

**JWT Configuration:**
- Secret: `BETTER_AUTH_SECRET` environment variable (minimum 32 characters)
- Example: `.env.example` at repository root shows requirement
- URL: `BETTER_AUTH_URL` for auth redirect configuration

**CORS Configuration:**
- Trusted origins: `CORS_ORIGIN` environment variable
- Backend: `itemize-graphql/src/index.ts` (lines 37-42)
  - Multiple origins supported (comma-separated)
  - Credentials enabled (for cookie-based auth)
  - Allowed headers: Content-Type, Authorization, X-Requested-With

## Monitoring & Observability

**Error Tracking:**
- None detected - No Sentry, Rollbar, or equivalent
- Manual error logging via Pino

**Logging:**
- Pino 10.0.0 (JSON/pretty logging)
  - Location: `itemize-graphql/src/logger.ts`
  - Development: Pretty-printed with colors and timestamps
  - Production: JSON format for log aggregation
  - Log level: Configurable via `LOG_LEVEL` environment variable (default: info)
  - Request logging: Fastify built-in with request IDs
  - GraphQL operation logging: Operation name, type, duration, authenticated status

**Metrics:**
- Prometheus metrics (prom-client 15.1.3)
  - Location: `itemize-graphql/src/metrics.ts`
  - HTTP metrics: Count and duration by method/route/status
  - GraphQL metrics: Operation count/duration by operationName/operationType
  - Default metrics: CPU, memory, event loop collected
  - Endpoint: `/metrics` (Prometheus format)

**Health Checks:**
- HTTP GET `/health` - Application health status
  - Location: `itemize-graphql/src/routes/health.ts`
  - Backpressure monitoring via @fastify/under-pressure
  - Configured thresholds: Event loop delay, heap usage, RSS, event loop utilization

## CI/CD & Deployment

**Hosting:**
- Docker containers
  - Backend image: `ghcr.io/bsteinig/itemize-graphql:latest`
  - Frontend image: `ghcr.io/bsteinig/itemize-web:latest`
  - Registry: GitHub Container Registry (GHCR)

- Docker Compose orchestration: `docker-compose.gateway.yml`
  - PostgreSQL 16 Alpine service
  - Nginx gateway service
  - Backend (Fastify) service
  - Frontend (Vite) service

**Reverse Proxy:**
- nginx (Alpine image)
  - Configuration: `gateway/nginx.conf`
  - Used for unified frontend/backend gateway
  - Port: 80 (internal), exposed to Traefik

- Traefik (external, assumed running separately)
  - TLS termination with Cloudflare resolver
  - Host-based routing for itemize.oceanus.sh
  - Labels configured in docker-compose.gateway.yml (lines 53-58)

**CI Pipeline:**
- Not detected in codebase - Likely in `.github/` or external system
- Build outputs: Docker images to GHCR
- Environment: Production image uses NODE_ENV=production, ENABLE_GRAPHIQL=false

## Environment Configuration

**Required Environment Variables:**
- `BETTER_AUTH_SECRET` - Authentication secret (minimum 32 characters)
  - Generate with: `openssl rand -base64 32`

**Database Configuration:**
- Option A (Default): Bundled PostgreSQL
  - `POSTGRES_USER` (default: itemize)
  - `POSTGRES_PASSWORD` (default: itemize)
  - `POSTGRES_DB` (default: itemize)

- Option B: External PostgreSQL
  - `DATABASE_URL` - Full connection string
  - Overrides Option A if set

**Application Configuration:**
- `NODE_ENV` - Development, production, or test
- `PORT` - Backend server port (default: 3000, production: 4000)
- `HOST` - Server bind address (default: 0.0.0.0)
- `LOG_LEVEL` - Pino log level (default: info)
- `ENABLE_GRAPHIQL` - Enable GraphQL IDE (default: true in dev, false in prod)
- `CORS_ORIGIN` - Comma-separated CORS origins (default: *)
- `BETTER_AUTH_URL` - Public auth URL for redirects (optional, auto-detected if not set)

**Gateway Configuration:**
- `ITEMIZE_PORT` - External gateway port (default: 8080)

**Secrets Location:**
- Environment variables: `.env` file (local development)
- Docker Compose: Environment variables in docker-compose.gateway.yml
- Production: Set via container orchestration platform (Kubernetes, Docker Compose, etc.)

**Example Configuration:**
- `.env.example` at repository root with all required and optional variables

## Webhooks & Callbacks

**Incoming:**
- No webhook receivers detected
- Health check endpoint: `GET /health`
- Metrics endpoint: `GET /metrics` (Prometheus format)

**Outgoing:**
- No outgoing webhooks detected
- No external API calls or notifications

**REST API Endpoints (Non-GraphQL):**
- `GET /health` - Health check
  - Location: `itemize-graphql/src/routes/health.ts`
  - Returns: Application health status and metadata

- `GET /metrics` - Prometheus metrics
  - Location: `itemize-graphql/src/routes/metrics.ts`
  - Returns: Prometheus-formatted metrics

- `GET /api/workspaces/:id/export` - Export workspace as ZIP
  - Location: `itemize-graphql/src/routes/workspace-transfer.ts`
  - Query params: includeHistory (boolean)
  - Authentication: Required (via Better Auth session)
  - Returns: ZIP file stream

- `POST /api/workspaces/:id/import` - Import workspace from ZIP
  - Location: `itemize-graphql/src/routes/workspace-transfer.ts`
  - Authentication: Required (via Better Auth session)
  - Body: multipart/form-data with ZIP file
  - Returns: Import preview or confirmation

- `GET /api/auth/*` - Better Auth handler
  - Location: `itemize-graphql/src/index.ts` (lines 86-122)
  - Routes all authentication requests to Better Auth
  - Handles: login, logout, session, providers

- `POST /graphql` - GraphQL endpoint
  - Location: Mercurius (Fastify plugin)
  - Supports: Queries, mutations, subscriptions (disabled)
  - Features: Batched queries, GraphQL depth limiting (depth: 10)
  - Authentication: Via Better Auth session from cookies

---

*Integration audit: 2025-02-17*
