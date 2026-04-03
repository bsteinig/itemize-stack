# Testing Patterns

**Analysis Date:** 2025-02-17

## Test Framework

**Runner:**
- Vitest 3.x for both backend and frontend
- Backend: `itemize-graphql/vitest.config.ts`
- Frontend: Uses Vitest implicitly through test dependencies

**Assertion Library:**
- Vitest built-in assertions (expect API)
- No additional assertion library needed

**Run Commands:**

Backend (itemize-graphql):
```bash
npm run test              # Run all tests once
npm run test:watch       # Watch mode - reruns on file changes
npm run test:ui          # Vitest UI for interactive test running
npm run test:coverage    # Generate coverage reports
npm run test:unit        # Run only unit tests (tests/unit)
npm run test:integration # Run only integration tests (tests/integration)
```

Frontend (itemize-web):
```bash
npm run test             # Run all tests once (through vitest)
```

## Test File Organization

**Location:**
- **Backend:** Separate `tests/` directory from `src/`
  - Co-located by feature: `tests/unit/`, `tests/integration/`
  - Helpers in `tests/helpers/`

- **Frontend:** Tests co-located with source
  - Test files alongside components (not yet heavily tested)
  - Testing library available but minimal test coverage observed

**Naming:**
- Suffix pattern: `*.test.ts` for unit tests, `*.test.ts` for integration tests
- Examples: `item-history.test.ts`, `tags.test.ts`, `auth/password.test.ts`

**Structure:**
```
itemize-graphql/
├── tests/
│   ├── helpers/
│   │   ├── database.ts      # Test database setup/teardown
│   │   └── server.ts        # Test server helpers
│   ├── unit/                # Unit tests (no DB)
│   │   ├── auth/
│   │   │   └── password.test.ts
│   │   ├── item-history.test.ts
│   │   ├── loaders/
│   │   └── repo/
│   └── integration/         # Integration tests (with DB)
└── src/
    └── repo/                # Database access layer
```

## Test Structure

**Suite Organization:**
```typescript
// Pattern from tests/unit/auth/password.test.ts
import { describe, it, expect } from 'vitest';
import { hash as hashPassword, verify as verifyPassword } from '../../../src/auth/password.js';

describe('Password Utilities', () => {
  describe('hashPassword', () => {
    it('should hash a password', async () => {
      const password = 'testpassword123';
      const hash = await hashPassword(password);
      
      expect(hash).toBeDefined();
      expect(hash).not.toBe(password);
    });

    it('should generate different hashes for the same password', async () => {
      const password = 'testpassword123';
      const hash1 = await hashPassword(password);
      const hash2 = await hashPassword(password);
      
      expect(hash1).not.toBe(hash2);
    });
  });

  describe('Security Properties', () => {
    it('should use Argon2id algorithm', async () => {
      const password = 'testpassword123';
      const hash = await hashPassword(password);
      
      expect(hash).toMatch(/^\$argon2id\$/);
    });
  });
});
```

**Setup/Teardown Pattern:**

Database tests use custom hook from helpers:
```typescript
// From tests/unit/tags.test.ts
import { useDatabaseTest, createTestWorkspace, createTestUser } from '../helpers/database.js';

describe('Tag Repository', () => {
  useDatabaseTest();  // Automatically sets up and tears down test DB
  
  describe('Tag CRUD operations', () => {
    it('should create a tag', async () => {
      const { workspace } = await createTestWorkspace({ name: 'Test Workspace' });
      // Test code here
    });
  });
});
```

**Assertion Pattern:**
- Expect statements used throughout
- Multiple assertions per test are common
- Example from password test:
  ```typescript
  expect(hash).toBeDefined();
  expect(hash).not.toBe(password);
  expect(hash.length).toBeGreaterThan(50);
  expect(hash).toMatch(/^\$argon2id\$/);
  ```

## Mocking

**Framework:** Vitest built-in mocking via `vi`

**Not heavily used in observed tests** - Instead tests use real databases and data

**Real database approach:**
- In-memory SQLite for fast, isolated tests: `new Database(':memory:')`
- Test DB created fresh for each test suite
- Real database operations tested (no mocking)
- This ensures tests catch actual database behavior

**Test database setup from `tests/helpers/database.ts`:**
```typescript
let testDb: ReturnType<typeof drizzle> | null = null;
let testSqlite: Database.Database | null = null;

export async function setupTestDb() {
  // Create in-memory database
  testSqlite = new Database(':memory:');
  testSqlite.pragma('journal_mode = WAL');
  
  testDb = drizzle(testSqlite, { schema });
  
  // Run migrations
  migrate(testDb, { migrationsFolder: './drizzle' });
  
  // Inject test database into application
  setDb(testDb);
  
  return testDb;
}
```

**What NOT to Mock:**
- Database operations - use real in-memory DB
- Authentication context - use test helpers to create sessions
- Type validation - test with real Zod schemas

**Custom Hook for DB Tests:**
```typescript
export function useDatabaseTest() {
  beforeAll(async () => {
    await setupTestDb();
  });

  beforeEach(async () => {
    await clearTestDb();  // Fresh data for each test
  });

  afterAll(async () => {
    await teardownTestDb();
  });
}
```

## Fixtures and Factories

**Test Data:**
Located in `tests/helpers/database.ts`:
```typescript
export async function createTestUser(overrides?: {
  email?: string;
  name?: string;
  password?: string;
}) {
  const db = getTestDb();
  const password = overrides?.password || 'testpass123';
  const passwordHash = await hash(password);
  
  const user = {
    id: uuidv4(),
    email: overrides?.email || `test-${uuidv4()}@example.com`,
    name: overrides?.name || `testuser-${uuidv4().slice(0, 8)}`,
    emailVerified: false,
    // ... more fields
  };
  
  const inserted = await db.insert(schema.users).values(user).returning();
  return { user: inserted[0] };
}

export async function createTestWorkspace(overrides?: { name?: string }) {
  const db = getTestDb();
  const { user } = await createTestUser();
  
  const workspace = {
    id: uuidv4(),
    name: overrides?.name || `Test Workspace ${uuidv4().slice(0, 4)}`,
    // ... more fields
  };
  
  const inserted = await db.insert(schema.workspaces).values(workspace).returning();
  await db.insert(schema.workspaceMembers).values({
    id: uuidv4(),
    workspaceId: inserted[0].id,
    userId: user.id,
    role: 'admin',
  });
  
  return { user, workspace: inserted[0] };
}
```

**Usage Pattern:**
```typescript
it('should create a tag', async () => {
  const { workspace } = await createTestWorkspace({ name: 'Test Workspace' });
  
  const tag = await createTag({
    id: uuidv4(),
    name: 'Important',
    color: '#FF0000',
    workspaceId: workspace.id,
  });

  expect(tag).toBeDefined();
  expect(tag.name).toBe('Important');
});
```

**Location:**
- `tests/helpers/database.ts` - Database fixtures and setup
- `tests/helpers/server.ts` - Server-related test helpers

## Coverage

**Requirements:** No hard enforcement observed; coverage optional

**View Coverage:**
```bash
npm run test:coverage
```

**Coverage Configuration** (from `vitest.config.ts`):
```typescript
coverage: {
  provider: 'v8',
  reporter: ['text', 'json', 'html'],
  exclude: [
    'node_modules/',
    'dist/',
    'data/',
    '**/*.d.ts',
    '**/*.config.*',
    '**/index.ts',
  ],
}
```

Reports excluded from coverage:
- node_modules
- dist (compiled output)
- Test data
- Type definitions
- Config files
- Index files (barrel exports)

## Test Types

**Unit Tests:**
- Scope: Single function or small module
- Location: `tests/unit/`
- Example: `tests/unit/auth/password.test.ts` tests password hashing in isolation
- No external dependencies (except in-memory DB setup)
- Fast execution, run in parallel

**Integration Tests:**
- Scope: Multiple components working together
- Location: `tests/integration/`
- Example: Full repository operations with database interactions
- Use real database (in-memory SQLite)
- May run sequentially to avoid resource conflicts

**E2E Tests:**
- Framework: Not used
- No observed E2E tests in codebase

## Test Configuration

**Vitest Config** (`itemize-graphql/vitest.config.ts`):
```typescript
export default defineConfig({
  test: {
    globals: true,                    // global test APIs (describe, it, expect)
    environment: 'node',              // Node.js environment for backend tests
    include: ['src/**/*.{test,spec}.ts', 'tests/**/*.{test,spec}.ts'],
    exclude: ['node_modules', 'dist', 'data'],
    
    coverage: {
      provider: 'v8',
      reporter: ['text', 'json', 'html'],
    },
    
    testTimeout: 10000,               // 10 second timeout per test
    hookTimeout: 10000,               // 10 second timeout for setup/teardown
    fileParallelism: false,           // Run test files sequentially
    
    sequence: {
      concurrent: false,              // Tests within file run sequentially
    },
    
    teardownTimeout: 5000,            // 5 second timeout for cleanup
    isolate: true,                    // Isolate test environments
  },
});
```

**Key Settings:**
- Sequential execution prevents port conflicts and resource contention
- 10-second timeout accommodates database operations and async setup
- Test environment is Node.js (not jsdom) for backend

## Common Patterns

**Async Testing:**
```typescript
// From password.test.ts
it('should verify correct password', async () => {
  const password = 'testpassword123';
  const hash = await hashPassword(password);
  const isValid = await verifyPassword(hash, password);
  
  expect(isValid).toBe(true);
});
```

- All tests are async (use `async () => {}`)
- Await database operations and async functions
- Vitest handles Promise resolution

**Error Testing:**
```typescript
// From tags.test.ts
it('should reject incorrect password', async () => {
  const password = 'testpassword123';
  const wrongPassword = 'wrongpassword456';
  const hash = await hashPassword(password);
  const isValid = await verifyPassword(hash, wrongPassword);
  
  expect(isValid).toBe(false);
});
```

- Assert on return values rather than catching errors
- For database: query returns null/undefined for not found
- For functions that throw: use `expect(() => fn()).toThrow()`

**Comprehensive Test Scenarios:**
```typescript
// From password.test.ts - multiple scenarios
describe('Security Properties', () => {
  it('should be slow enough to prevent brute force', async () => {
    const password = 'testpassword123';
    const startTime = Date.now();
    await hashPassword(password);
    const duration = Date.now() - startTime;
    
    expect(duration).toBeGreaterThanOrEqual(10);
  });

  it('should produce consistent verification results', async () => {
    const password = 'testpassword123';
    const hash = await hashPassword(password);
    
    const results = await Promise.all([
      verifyPassword(hash, password),
      verifyPassword(hash, password),
      verifyPassword(hash, password),
    ]);
    
    expect(results).toEqual([true, true, true]);
  });
});
```

- Tests cover happy path, edge cases, and security properties
- Use `Promise.all()` to test concurrent operations
- Performance tests verify timing constraints

## Test Data Isolation

**Per-Test Isolation:**
```typescript
describe('Tag Repository', () => {
  useDatabaseTest();  // Sets up fresh DB per test file
  
  // Database is cleared before each test
  // Each test starts with clean state
});
```

- `beforeEach` calls `clearTestDb()` to reset all tables
- Each test runs in isolation
- No test data persists between tests
- Prevents test flakiness and ordering issues

**Database Cleanup Order:**
```typescript
export async function clearTestDb() {
  if (!testDb) return;
  
  await testDb.delete(schema.recentViews);
  await testDb.delete(schema.items);
  await testDb.delete(schema.categories);
  await testDb.delete(schema.locations);
  await testDb.delete(schema.workspaceMembers);
  await testDb.delete(schema.workspaces);
  await testDb.delete(schema.apiKeys);
  await testDb.delete(schema.users);
}
```

- Order respects foreign key constraints
- Delete leaf entities first, parent entities last

---

*Testing analysis: 2025-02-17*
