# Codebase Concerns

**Analysis Date:** 2025-02-17

## Tech Debt

### Monolithic GraphQL Resolvers File

**Issue:** Single resolver file handling all GraphQL operations is too large and difficult to maintain.

**Files:** `itemize-graphql/src/graphql/resolvers.ts` (1,704 lines)

**Impact:** 
- Difficult to locate specific resolvers
- High risk of merge conflicts in team environment
- Slow IDE performance when navigating
- Harder to test individual resolvers in isolation
- Makes it unclear which resolvers depend on which loaders

**Fix approach:** 
- Split resolvers by entity type (items.ts, categories.ts, tags.ts, etc.)
- Use a resolver composition pattern or Mercurius plugins
- Each domain can have its own resolver file (~200-300 lines max)
- Create a main resolvers/index.ts that combines them

### Type Safety Issues with `as any` Coercions

**Issue:** Multiple type coercions bypass TypeScript safety, hiding potential bugs.

**Files:** 
- `itemize-graphql/src/index.ts` (lines 132, 157): Mercurius resolvers cast
- `itemize-graphql/src/repo/items.ts` (lines 113, 119, 161, 167): Enum coercions
- `itemize-graphql/src/repo/search.ts` (lines 202, 248, 310, 356, 418, 464): Row mapping coercions

**Impact:**
- Enum filtering (`condition`, `privacy`) types not verified at compile time
- Search result row mapping assumes column names exist
- GraphQL schema and resolvers can drift without catching errors

**Fix approach:**
- Create proper TypeScript types from database rows using `drizzle-orm` type inference
- Use const assertions for enum values instead of casting
- Create row mappers with explicit type contracts
- Target: 0 `as any` in repo and resolvers

### Incomplete Frontend Features (TODOs)

**Issue:** Multiple features placeholder-only, not yet implemented.

**Files:**
- `itemize-web/src/components/workspace/workspace-tabs.tsx:67`: `updateWorkspaceMember` mutation not wired
- `itemize-web/src/routes/_app/_layout/locations/$id.tsx:95`: Bulk tag editor not implemented
- `itemize-web/src/routes/_app/_layout/locations/$id.tsx:142`: Export functionality stub
- `itemize-web/src/routes/_app/_layout/locations/$id.tsx:147`: Archive functionality stub
- `itemize-web/src/routes/_app/_layout/items/$id.tsx:144`: Bulk tag editor not implemented
- `itemize-web/src/routes/_app/_layout/items/$id.tsx:244`: Export functionality stub
- `itemize-web/src/routes/_app/_layout/items/$id.tsx:249`: Archive functionality stub
- `itemize-web/src/routes/_app/_layout/categories/$id.tsx:100`: Bulk tag editor not implemented
- `itemize-web/src/routes/_app/_layout/categories/$id.tsx:147`: Export functionality stub
- `itemize-web/src/routes/_app/_layout/categories/$id.tsx:152`: Archive functionality stub

**Impact:**
- Inconsistent UX across entity types (Items, Categories, Locations)
- Users expect these operations to work but they error out
- Code review burden when these are finally implemented

**Fix approach:**
- Prioritize and implement bulk tag editor as a shared component used across all entity detail pages
- Implement export/archive as batch operations available from the backend
- Create a tracking issue to complete before production release

## Known Bugs

### Console Logging in Production Code

**Issue:** Console.log statements left in production code paths, no structured logging in some areas.

**Files:**
- `itemize-graphql/src/services/workspace-transfer/export.ts` (lines 360-361): Workspace export logs
- `itemize-graphql/src/services/workspace-transfer/import.ts` (lines 305, 311, 316, 320, 635-636): Import process logs
- `itemize-web/src/components/providers/app-context.tsx` (lines 89, 118, 136, 141): Workspace context logs

**Trigger:** Run export/import or switch workspaces; check browser/server console for output

**Workaround:** None - logs appear in console but don't block functionality

**Fix approach:**
- Use logger instance (already configured with Pino in backend) instead of console.log
- Add debug-level logging that can be toggled via env var
- In frontend, use appropriate error boundaries and structured logging instead of console

### JSON.parse Without Error Handling

**Issue:** JSON parsing in import service could fail silently or throw unhandled errors.

**Files:** `itemize-graphql/src/services/workspace-transfer/import.ts:183`

**Trigger:** Corrupted or non-UTF8 JSON files in export zip

**Current mitigation:** `parseExportData` function wraps in try-catch and returns ValidationError[], but direct `JSON.parse` call not protected

**Recommendations:**
- Wrap `JSON.parse` in try-catch
- Return specific error type for malformed JSON
- Add test case for corrupted JSON in import validation tests

## Security Considerations

### API Key Storage and Transmission

**Issue:** API keys stored in database and transmitted in GraphQL queries need proper handling.

**Files:** 
- `itemize-graphql/src/db/schema.ts` (lines 80-85): API key table with keyHash, keyPrefix, keyLastFour
- `itemize-graphql/src/graphql/schema.ts` (lines 662, 669): GraphQL key fields

**Current mitigation:** Keys are hashed in database (keyHash), only prefix shown to users (keyPrefix), last 4 digits stored (keyLastFour)

**Risk:** 
- If API key creation endpoint not properly protected, could generate unlimited keys
- Key rotation not implemented - old keys never expire

**Recommendations:**
- Implement API key expiration/TTL
- Add rate limiting on key creation endpoint
- Log all key creation/rotation events for audit trail
- Return full key only once at creation time (not retrievable later)

### SQL Injection Prevention

**Issue:** Using Drizzle ORM provides parametrized query protection, but raw SQL in search.ts needs verification.

**Files:** `itemize-graphql/src/repo/search.ts` (lines 20, 100-200): Raw SQL FTS queries

**Current mitigation:** Using template literals with sql`` function from drizzle-orm, which prevents SQL injection

**Risk:** Low - Drizzle's sql`` function properly escapes values

**Recommendation:** Continue using Drizzle query builder; never construct SQL strings directly

### CORS Configuration

**Issue:** CORS configured to allow wildcard or broad origins in development mode.

**Files:** `itemize-graphql/src/index.ts` (line 38)

**Current:**
```typescript
origin: env.CORS_ORIGIN === '*' ? true : env.CORS_ORIGIN.split(','),
```

**Risk:** 
- Setting `CORS_ORIGIN=*` in production allows any domain to make requests
- No credentials check when origin is wildcard

**Recommendations:**
- Explicitly whitelist allowed origins; never use '*' in production
- Validate env.CORS_ORIGIN format at startup
- Return error if CORS_ORIGIN not set in production (NODE_ENV=production)

### Authentication Context Enforcement

**Issue:** Auth guards use thrown errors, which could bypass checks if not awaited.

**Files:** `itemize-graphql/src/auth/context.ts` (lines 17-51): Auth enforcement functions

**Current approach:** Functions throw Error on auth failure; assumed to be awaited by resolvers

**Risk:** If a resolver doesn't await requireAuth/requireWorkspaceMembership, check is skipped

**Recommendations:**
- Add TypeScript return type `never` to auth guard functions to force compilation error if not awaited
- Create middleware that enforces auth context exists before resolver runs
- Add integration tests verifying unauthenticated requests are rejected

## Performance Bottlenecks

### Search Query Complexity

**Issue:** Full-text search uses multiple fallback queries (exact → BM25 → fuzzy) causing repeated database hits.

**Files:** `itemize-graphql/src/repo/search.ts` (lines 80-200)

**Problem:** 
- Three separate SQL queries per search attempt (exact match, then BM25, then fuzzy)
- No caching between attempts
- Each search result mapping casts results `as any[]`

**Cause:** Multiple search strategies needed for different query types

**Improvement path:**
- Combine exact + BM25 + fuzzy into single query with UNION
- Cache search results at request level (dataloader-style)
- Benchmark search performance with > 10k items per workspace

### Invalidation Registry Complexity

**Issue:** 758-line centralized cache invalidation file is hard to maintain and verify.

**Files:** `itemize-web/src/lib/invalidation-registry.ts`

**Problem:**
- Large switch-case structure for different mutation types
- Manual mapping of mutations to affected query keys
- Risk of forgetting to invalidate related queries
- Difficult to verify all cache invalidation paths

**Impact:** 
- Stale cache if invalidation rule forgotten
- User sees outdated data after mutation

**Improvement path:**
- Create entity-specific invalidation modules (invalidators/items.ts, invalidators/tags.ts)
- Use reverse dependency tracking to auto-invalidate related queries
- Add test coverage for each invalidation rule

### N+1 Query Risk in Resolvers

**Issue:** While DataLoaders are implemented, resolvers could still issue individual queries in loops.

**Files:** `itemize-graphql/src/graphql/resolvers.ts` (1700+ lines)

**Current mitigation:** DataLoaders configured for common relationships (users, categories, workspaces, tags, metadata)

**Risk areas:**
- Custom resolvers accessing database directly instead of loaders
- Nested resolver fields that don't batch-load related entities
- Mutations that update multiple rows without batch operations

**Recommendation:**
- Add database query logging to resolvers in development
- Monitor slow queries in production
- Test resolver performance with nested queries (e.g., workspace.members.user)

### Unoptimized Item History Queries

**Issue:** Item history pagination and detail loading could be inefficient at scale.

**Files:** 
- `itemize-graphql/src/repo/item-history.ts` (397 lines)
- `itemize-graphql/src/loaders/item-history.ts`: Batch loading

**Impact:** Loading 1000+ item history records shows all at once if limit not enforced

**Current:** Pagination exists but check if default limit is reasonable

**Improvement path:**
- Set max limit on history queries (e.g., 100 records max)
- Add index on items.id + created_at for faster sorting

## Fragile Areas

### Workspace Transfer (Import/Export) Service

**Files:**
- `itemize-graphql/src/services/workspace-transfer/export.ts` (367 lines)
- `itemize-graphql/src/services/workspace-transfer/import.ts` (704 lines)
- `itemize-graphql/src/services/workspace-transfer/validation.ts` (486 lines)
- `itemize-graphql/src/services/workspace-transfer/id-remapper.ts` (200 lines)

**Why fragile:** 
- Complex multi-step process: validation → zip creation → streaming → unzip → ID remapping → database insertion
- Handles entity relationships that must stay consistent (items → categories, tags → items, etc.)
- ID remapping logic is tightly coupled to import sequence
- Large amounts of JSON serialization/deserialization

**Safe modification:**
- Never change schema.ts fields without updating export.ts field mapping
- Run full import/export cycle test after any validation schema change
- Add integration tests for each entity type combination
- Document the version format in manifest.ts

**Test coverage gaps:**
- Export with circular dependencies in categories
- Import when workspace already has conflicting tags/categories
- Partial file uploads (corrupt zip)
- Extremely large exports (100k+ items)

### Color Picker Component with Experimental APIs

**Files:** `itemize-web/src/components/ui/color-picker.tsx`

**Why fragile:**
- Uses EyeDropper API which is experimental/not standardized
- Falls back to text input on browsers without support
- Type assertions with `@ts-expect-error` suggest type definition mismatches

**Safe modification:**
- Test on multiple browsers (Safari, Firefox, Chrome) before changes
- Maintain fallback text input path
- Check browser support before EyeDropper API usage

**Potential issues:**
- Safari may not support EyeDropper; users get no visual picker
- Component state could become inconsistent if user cancels picker mid-selection

### GraphQL Schema and Resolvers Synchronization

**Files:**
- `itemize-graphql/src/graphql/schema.ts` (710 lines)
- `itemize-graphql/src/graphql/resolvers.ts` (1704 lines)

**Why fragile:**
- Schema definition and resolver implementation are separate
- Adding new field to schema requires adding resolver
- Easy to define field in schema but forget resolver implementation
- No automated checks that all schema fields have resolvers

**Safe modification:**
- Always update both schema.ts and resolvers.ts together
- Search for field name in resolvers when adding new schema fields
- Run type checking and tests after any schema changes

**Test coverage gap:**
- Schema completeness tests (all fields have resolvers)
- Field nullability tests (schema matches database)

## Scaling Limits

### PostgreSQL Connection Pool

**Issue:** Database connection limits not explicitly configured or monitored.

**Files:** `itemize-graphql/src/db/index.ts`

**Current capacity:** Default Drizzle ORM connection pool (typically 1-2 connections per instance)

**Limit:** Single backend instance can handle ~100 concurrent requests before connection pool exhaustion

**Scaling path:**
- Configure pool size explicitly (currently using defaults)
- Monitor active connections in Prometheus metrics
- Use connection pooler (PgBouncer) for production
- Implement request queuing when pool exhausted

### Frontend Bulk Operations Limits

**Issue:** Bulk add/update operations not limited per request.

**Files:** `itemize-web/src/routes/_app/_layout/add.tsx` (840 lines)

**Current:** User can potentially add unlimited items in single operation

**Limit:** Server-side batch size not enforced; UI allows unlimited selections

**Scaling path:**
- Add server-side max batch size validation (e.g., max 1000 items per bulk operation)
- Add client-side warning when batch > 100 items
- Implement progress bar for long-running bulk operations

### Frontend Query Cache Growth

**Issue:** TanStack Query cache can grow unbounded with large datasets.

**Files:** `itemize-web/src/lib/invalidation-registry.ts`, query hooks

**Current:** Cache configuration not visible; assumes sensible defaults

**Impact:** Long-session users (8+ hours) might have large cache in memory

**Scaling path:**
- Explicitly configure query cache time-to-live (e.g., 5 minutes)
- Set maximum cache size
- Add memory usage metrics to browser dev tools

## Dependencies at Risk

### Better-Auth Version Mismatch

**Issue:** Backend and frontend use different Better-Auth versions.

**Files:**
- `itemize-graphql/package.json`: `@better-auth/core@^1.3.34`, `better-auth@^1.3.34`
- `itemize-web/package.json`: `better-auth@^1.3.28`

**Risk:** Mismatched versions could cause authentication failures or type mismatches

**Impact:** Auth tokens from backend not recognized by frontend; session issues

**Migration plan:** 
- Align both to same minor version (1.3.34 in web)
- Test full auth flow after upgrade
- Check Breaking changes in Better-Auth CHANGELOG

### Experimental EyeDropper API

**Issue:** Color picker relies on experimental EyeDropper API with no standardization status.

**Files:** `itemize-web/src/components/ui/color-picker.tsx:320`

**Risk:** API could be deprecated or change signature in future browsers

**Impact:** Color picker feature breaks on older/alternative browsers

**Migration plan:**
- Monitor EyeDropper API standardization progress
- Test on quarterly basis to catch breaking changes
- Have ready-to-deploy fallback if API removed

### Argon2 Password Hashing

**Issue:** Argon2 native module requires compilation; could break on new Node versions.

**Files:** `itemize-graphql/package.json`: `argon2@^0.44.0`

**Risk:** 
- Node.js version updates could break compilation
- Different architectures (ARM vs x86) have different binary availability

**Current mitigation:** `pnpm.onlyBuiltDependencies` lists `argon2`

**Recommendations:**
- Document required build tools in CONTRIBUTING.md
- Consider Bcrypt as fallback if compilation issues arise
- Test on CI/CD for multiple Node versions

## Missing Critical Features

### Lack of Audit Logging

**Problem:** No comprehensive audit trail for workspace/data modifications.

**Impact:** 
- Cannot track who deleted/modified an item
- No recovery of deleted workspace data
- Non-compliance with data governance requirements

**Blocks:** 
- Enterprise deployments requiring audit compliance
- Restoration of accidentally deleted data
- Forensic investigation of data issues

**Implementation approach:**
- Add audit_log table tracking mutations
- Record user_id, timestamp, entity_type, operation, old_value, new_value
- Implement UI to view audit history

### No Soft Deletes for Metadata Definitions

**Problem:** Deleting metadata definition immediately cascades to all metadata values.

**Impact:** Users lose metadata history when definition is deleted

**Blocks:** 
- Re-organizing metadata structure without data loss
- Temporarily hiding metadata from UI

**Implementation approach:**
- Add deleted flag to metadata_definitions table
- Update queries to filter deleted=false
- Allow users to restore deleted definitions with data

### Rate Limiting Not Implemented

**Problem:** API has no rate limiting; no protection against abuse.

**Files:** `itemize-graphql/src/index.ts`

**Impact:**
- Malicious user can spam API requests causing DoS
- Runaway client code (infinite loop fetching) could crash server

**Blocks:**
- Public deployment
- SaaS multi-tenant usage

**Implementation approach:**
- Add rate limiter middleware (e.g., `@fastify/rate-limit`)
- Limit per user (auth) and per IP (anonymous)
- Implement tiered limits (e.g., 100 req/min for users, 10 req/min for anonymous)

### No Request Size Limits

**Problem:** Large file uploads or bulk operations unbounded.

**Files:** `itemize-graphql/src/index.ts`

**Impact:**
- Memory exhaustion from massive uploads
- GraphQL query complexity DoS

**Implementation approach:**
- Configure max JSON payload size in Fastify
- Limit max file upload size
- Implement GraphQL query complexity analysis

### Missing Search Sorting Options

**Problem:** Search results don't support sorting (by relevance, date, name).

**Files:** `itemize-graphql/src/repo/search.ts`

**Impact:** Users can't organize search results the way they want

**Blocks:** Better search UX for large workspaces

**Implementation approach:**
- Add optional `sortBy` parameter to search query
- Support: relevance (default), name, created_at, updated_at
- Add sort UI controls to search results

## Test Coverage Gaps

### Frontend Component Tests Missing

**What's not tested:** 
- UI components (color-picker.tsx, emoji-picker.tsx, datatable components)
- Complex components like workspace-tabs.tsx (handles member removal, tag creation)
- Form validation in bulk-add flows

**Files:** `itemize-web/src/components/ui/`, `itemize-web/src/components/workspace/`

**Risk:** UI regressions go unnoticed; complex mutations have silent failures

**Priority:** High

**Next steps:**
- Add @testing-library/react tests for color-picker
- Add form tests for bulk-add flows
- Test member removal dialog and confirmations

### Backend Resolver Tests Minimal

**What's not tested:**
- Authorization checks (requireWorkspaceMembership, requireRole)
- Permission denied scenarios
- Edge cases in bulk operations (duplicate IDs, invalid category references)
- Error recovery in workspace transfer

**Files:** `itemize-graphql/tests/unit/` - mostly repo/search tests, minimal resolver tests

**Risk:** Authorization bypass or data corruption undetected

**Priority:** High

**Next steps:**
- Add test for each resolver permission level
- Test bulk operations with invalid/conflicting data
- Test import with partially corrupted archives

### Integration Test Gaps

**What's not tested:**
- Full import/export cycle with all entity types
- Workspace switching and member permissions
- Tag application across items and categories
- Metadata operations across different definition types

**Risk:** 
- Import produces unusable workspaces
- Cross-entity consistency violated
- Users locked out of workspaces

**Priority:** Medium

**Next steps:**
- Add full round-trip export/import test
- Test permission boundaries between workspaces
- Test metadata with all definition types

### E2E Tests

**Status:** Not implemented

**What's needed:**
- Full user workflows (create workspace → add items → apply tags → export)
- Search and filter operations
- Team collaboration scenarios
- Mobile responsiveness

**Risk:** Release-blocking bugs only found by manual testing

**Priority:** Medium (after unit/integration coverage improved)

---

*Concerns audit: 2025-02-17*
