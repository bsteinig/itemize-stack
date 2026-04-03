# Coding Conventions

**Analysis Date:** 2025-02-17

## Naming Patterns

**Files:**
- TypeScript files: `kebab-case.ts` (e.g., `item-history.ts`, `workspace-members.ts`)
- Component files: `PascalCase.tsx` (e.g., `AlertDialog.tsx`, `SearchableEntitySelect.tsx`)
- React hooks: `use-kebab-case.ts` (e.g., `use-current-workspace.ts`, `use-create-workspace.ts`)
- Index files: `index.ts` for re-exporting modules (e.g., `src/hooks/workspace/index.ts`)

**Functions:**
- camelCase for all function names: `createItem()`, `findItemById()`, `requireAuth()`
- Database repository functions follow pattern: `find*()`, `create*()`, `update*()`, `delete*()`, `restore*()`
  - Example: `findItemById()`, `createTag()`, `updateWorkspace()`, `deleteCategory()`
- Utility functions are standalone: `cn()`, `createInitials()`, `hashPassword()`
- React hooks start with `use` prefix: `useCurrentWorkspace()`, `useSearch()`
- Components export as named exports, functions are declared as functions: `function AlertDialog()`
- Test helpers use `camelCase`: `createTestUser()`, `createTestWorkspace()`, `useDatabaseTest()`

**Variables:**
- Unused variables prefixed with underscore: `_` or `_variableName`
  - ESLint rule: `@typescript-eslint/no-unused-vars: ['error', { argsIgnorePattern: '^_' }]`
- Constants in regular camelCase: `pinoConfig`, `queryClient`
- Database/schema imports use PascalCase: `type Item`, `type NewItem`

**Types:**
- Interface names: PascalCase, no prefix (e.g., `interface Item`, `interface AuthSession`, `interface ItemFilters`)
- Generic types in camelCase on usage: `Promise<Item>`, `Record<string, string>`
- Type aliases exported with `type` keyword: `export type ItemFilters = { ... }`
- Component prop types derived from React generics: `React.ComponentProps<typeof AlertDialogPrimitive.Root>`

## Code Style

**Formatting:**
- **Backend (itemize-graphql):**
  - Print width: 100 characters
  - Tab width: 2 spaces
  - Arrow parens: always (e.g., `(x) => x + 1`)
  - Trailing commas: ES5 (include in objects/arrays, not function params)
  - Single quotes: true
  - Semicolons: true
  - Config: `.prettierrc` with semi: true, trailingComma: "es5", singleQuote: true, printWidth: 100

- **Frontend (itemize-web):**
  - Print width: 80 characters
  - Tab width: 2 spaces
  - Arrow parens: avoid (e.g., `x => x + 1`)
  - Trailing commas: ES5
  - Single quotes: true
  - Semicolons: true
  - Config: `.prettierrc` with arrowParens: "avoid", printWidth: 80

**Linting:**
- ESLint with TypeScript ESLint parser
- Backend: `eslint.config.js` uses @eslint/js, @typescript-eslint plugins
- Frontend: Additional eslint-plugin-react, eslint-plugin-react-hooks, eslint-plugin-react-refresh
- Key rules:
  - `@typescript-eslint/explicit-function-return-type: 'off'` - Return types optional
  - `@typescript-eslint/no-explicit-any: 'warn'` - Discourage but allowed
  - `@typescript-eslint/no-unused-vars: ['error', { argsIgnorePattern: '^_' }]` - Unused vars with _ prefix allowed
  - `react/prop-types: 'off'` (frontend) - Use TypeScript instead of PropTypes
  - React refresh rules for HMR: `react-refresh/only-export-components`

**TypeScript Configuration:**
- Backend (`itemize-graphql/tsconfig.json`):
  - Target: ES2022
  - Module: ES2022
  - Strict mode: true (strict type checking enabled)
  - noUnusedLocals: true
  - noUnusedParameters: true
  - noImplicitReturns: true
  - noFallthroughCasesInSwitch: true

- Frontend (`itemize-web/src`) follows similar strict config

## Import Organization

**Order:**
1. External third-party packages: `import React from 'react'`
2. Internal type imports: `import type { Item } from '../types'`
3. Internal module imports: `import { cn } from '@/utils'`
4. File extension must be explicit: `.js` for ES modules

**Path Aliases:**
- Frontend uses `@/` alias: `@/utils`, `@/components/ui`, `@/hooks`, `@/types`, `@/graphql`, `@/lib`
- Frontend queries: `@/graphql` for GraphQL operations
- Backend uses relative paths with `.js` extensions: `./src/auth/index.js`, `../repo/items.js`

**Examples from codebase:**
```typescript
// Backend pattern (itemize-graphql)
import { FastifyInstance } from 'fastify';
import type { MercuriusContext } from 'mercurius';
import type { Loaders } from '../loaders/index.js';
import { findUserById, findUsersInSharedWorkspaces } from '../repo/users.js';

// Frontend pattern (itemize-web)
import { useQuery } from '@tanstack/react-query';
import { graphql } from '@/graphql';
import { graphqlClient } from '@/lib/graphql-client';
import { cn } from '@/utils';
import { Button } from '@/components/ui/button';
```

## Error Handling

**Patterns:**
- Errors thrown as `Error` or `new Error(message)` with descriptive messages
- Error messages follow pattern: "Action failed" or "Validation failed"
- Examples from codebase:
  - `throw new Error('Authentication required')`
  - `throw new Error('You do not have permission to access this resource')`
  - `throw new Error('Workspace not found')`
  - `throw new Error('Item not found')`

- Try-catch blocks used for critical operations: `try { await operation() } catch { logger.error() }`
- Async functions don't require explicit error throws; GraphQL/Fastify handle error propagation

**Database operations:**
- No explicit error throwing; assume operations succeed or return undefined/empty array
- Example: `await findItemById(id)` returns `undefined` if not found, no throw
- This delegates validation to resolver layer

**Authentication/Authorization:**
- Guard functions throw immediately: `requireAuth()`, `requireWorkspaceMembership()`
- Guards are called at resolver entry points before database operations
- Example from `src/auth/context.ts`:
  ```typescript
  export function requireAuth(context: AuthSession) {
    if (!context.session || !context.user.id) {
      throw new Error('Authentication required');
    }
  }
  ```

## Logging

**Framework:** Pino (backend) and console (frontend)

**Backend Patterns:**
- Uses `fastify.log` and `request.log` from Fastify request context
- Log levels configured via `LOG_LEVEL` env var (default: info)
- Pretty-print in development, JSON in production (pino-pretty)
- Log format uses object notation: `logger.info({ userId, action }, 'Action message')`
- Example from `src/index.ts`:
  ```typescript
  request.log.info({ method, url, statusCode, duration }, 'Request completed');
  fastify.log.info({ operationName, operationType, fields, duration }, 'GraphQL operation completed');
  ```

- Metrics logging for observability: operation counters and duration histograms
- Don't log directly to console; use `fastify.log` or `request.log`

**Frontend Patterns:**
- Use console methods directly (no structured logging)
- Not heavily logged in UI code; errors handled via Toast notifications
- GraphQL DevTools available in dev mode for query inspection

## Comments

**When to Comment:**
- Document non-obvious logic or algorithms
- Explain WHY, not WHAT (code shows what)
- Mark important security or performance considerations
- Document breaking changes or migration notes

**JSDoc/TSDoc:**
- Used for public functions and exports
- Example from `tests/helpers/database.ts`:
  ```typescript
  /**
   * Setup test database before tests
   * Creates an in-memory SQLite database and runs migrations
   */
  export async function setupTestDb() { }

  /**
   * Test database instance
   * Uses in-memory SQLite for fast, isolated tests
   */
  let testDb: ReturnType<typeof drizzle> | null = null;
  ```

- Include param types and return type descriptions for complex functions

## Function Design

**Size:** Functions typically 5-40 lines
- Resolver functions and repository functions can be longer for multi-step operations
- Utility functions kept concise: `cn()` is 3 lines, `createInitials()` is 9 lines

**Parameters:**
- Use object destructuring for functions with multiple parameters
- TypeScript enforces parameter types; no type comments needed
- Optional parameters with `?` and defaults in signature
- Example: `function createTag({ id, name, color, workspaceId }: TagInput)`

**Return Values:**
- Explicit return statements used
- No implicit `undefined` returns; return or throw
- Promise-based for async: `async function name(): Promise<Type>`
- GraphQL resolvers return the resolved value directly; error handling is automatic

**Void Functions:**
- Used for setup/teardown in tests: `beforeAll()`, `afterAll()`
- Cleanup functions don't return values: `teardownTestDb(): void`

## Module Design

**Exports:**
- Mix of named and default exports
- Most modules use named exports for functions
- Example from `src/auth/context.ts`:
  ```typescript
  export function requireAuth(context: AuthSession) { }
  export async function requireWorkspaceMembership(context, workspaceId) { }
  export type WorkspaceRole = 'admin' | 'member' | 'viewer';
  ```

**Barrel Files:**
- Index files re-export for convenience
- Example `src/loaders/index.ts` exports all loader functions
- Frontend hooks use barrel files: `src/hooks/workspace/index.ts`
- Creates convenient import paths: `import { useWorkspace } from '@/hooks/workspace'`

**Module Organization:**
- Backend: `src/repo/` contains all data access functions
- Backend: `src/auth/` contains auth logic
- Backend: `src/loaders/` contains DataLoader instances
- Frontend: `src/components/ui/` contains UI primitives
- Frontend: `src/hooks/` organized by domain (workspace, items, tags, etc.)
- Frontend: `src/types/` contains domain types
- Frontend: `src/lib/` contains utilities and clients
- Frontend: `src/utils/` contains pure utility functions

## Validation

**Framework:** Zod (used in both backend and frontend)

**Pattern:**
- Validation schemas defined close to where they're used
- GraphQL resolvers validate input before database operations
- Example: `validate()` function in backend validates resolver inputs
- Frontend uses Zod with TanStack Form for form validation

**Practices:**
- Schemas describe expected data shape
- Validation errors thrown before database calls
- TypeScript inference from schemas where possible

---

*Convention analysis: 2025-02-17*
