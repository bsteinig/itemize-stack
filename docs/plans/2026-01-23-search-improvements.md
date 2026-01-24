# Search Improvements Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Upgrade search from SQL LIKE to PostgreSQL FTS + Trigram for typo tolerance, stemming, and faster queries.

**Architecture:** Add `search_vector` tsvector columns to items/categories/locations tables. Use GIN indexes for FTS and trigram indexes for fuzzy matching. Frontend adds debouncing to global search and optional autocomplete.

**Tech Stack:** PostgreSQL pg_trgm extension, Drizzle ORM raw SQL, React Query, TanStack Router

---

## Task 1: Create Database Migration for pg_trgm and Search Vectors

**Files:**
- Create: `itemize-graphql/drizzle/0001_search_fts_trigram.sql`

**Step 1: Write the migration SQL**

Create file `itemize-graphql/drizzle/0001_search_fts_trigram.sql`:

```sql
-- Enable trigram extension for fuzzy matching
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Add search_vector column to categories (generated column)
ALTER TABLE categories ADD COLUMN search_vector tsvector
  GENERATED ALWAYS AS (
    setweight(to_tsvector('english', coalesce(name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(description, '')), 'B')
  ) STORED;

-- Add search_vector column to locations (generated column)
ALTER TABLE locations ADD COLUMN search_vector tsvector
  GENERATED ALWAYS AS (
    setweight(to_tsvector('english', coalesce(name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(description, '')), 'B')
  ) STORED;

-- Add search_vector column to items (manual, updated by trigger due to metadata)
ALTER TABLE items ADD COLUMN search_vector tsvector;

-- Create GIN indexes for full-text search
CREATE INDEX items_search_idx ON items USING GIN(search_vector);
CREATE INDEX categories_search_idx ON categories USING GIN(search_vector);
CREATE INDEX locations_search_idx ON locations USING GIN(search_vector);

-- Create GIN trigram indexes for fuzzy name matching
CREATE INDEX items_name_trgm_idx ON items USING GIN(name gin_trgm_ops);
CREATE INDEX categories_name_trgm_idx ON categories USING GIN(name gin_trgm_ops);
CREATE INDEX locations_name_trgm_idx ON locations USING GIN(name gin_trgm_ops);

-- Function to update item search vector (includes metadata)
CREATE OR REPLACE FUNCTION items_update_search_vector() 
RETURNS trigger AS $$
DECLARE
  metadata_text TEXT;
BEGIN
  -- Aggregate all metadata string values for this item
  SELECT string_agg(value_string, ' ')
  INTO metadata_text
  FROM metadata
  WHERE item_id = NEW.id;

  -- Build the search vector with weights
  -- A = name (highest), B = description, C = rfid_tag, D = metadata
  NEW.search_vector := 
    setweight(to_tsvector('english', coalesce(NEW.name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
    setweight(to_tsvector('english', coalesce(NEW.rfid_tag, '')), 'C') ||
    setweight(to_tsvector('english', coalesce(metadata_text, '')), 'D');
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger on items insert/update
CREATE TRIGGER items_search_vector_update
  BEFORE INSERT OR UPDATE ON items
  FOR EACH ROW EXECUTE FUNCTION items_update_search_vector();

-- Function to update item search vector when metadata changes
CREATE OR REPLACE FUNCTION metadata_update_item_search() 
RETURNS trigger AS $$
BEGIN
  -- Touch the parent item to trigger its search vector update
  UPDATE items SET updated_at = NOW() 
  WHERE id = COALESCE(NEW.item_id, OLD.item_id);
  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

-- Trigger on metadata changes
CREATE TRIGGER metadata_search_update
  AFTER INSERT OR UPDATE OR DELETE ON metadata
  FOR EACH ROW EXECUTE FUNCTION metadata_update_item_search();

-- Backfill existing items (touch each row to trigger vector generation)
UPDATE items SET updated_at = updated_at WHERE deleted = false;
```

**Step 2: Run the migration**

Run: `pnpm db:migrate`
Working directory: `itemize-graphql`
Expected: Migration applies successfully

**Step 3: Verify indexes exist**

Run: `psql -d itemize -c "\di *search*" && psql -d itemize -c "\di *trgm*"`
Expected: Shows 6 indexes (3 search, 3 trgm)

**Step 4: Commit**

```bash
git add itemize-graphql/drizzle/0001_search_fts_trigram.sql
git commit -m "feat(db): add FTS and trigram indexes for search"
```

---

## Task 2: Update Drizzle Schema with search_vector Column

**Files:**
- Modify: `itemize-graphql/src/db/schema.ts:264-308` (items table)
- Modify: `itemize-graphql/src/db/schema.ts:188-221` (categories table)
- Modify: `itemize-graphql/src/db/schema.ts:226-259` (locations table)

**Step 1: Add search_vector to items table definition**

In `itemize-graphql/src/db/schema.ts`, add after line 306 (before the closing of items table):

```typescript
    searchVector: text('search_vector'), // tsvector stored as text for Drizzle compatibility
```

**Step 2: Add search_vector to categories table definition**

In `itemize-graphql/src/db/schema.ts`, add after line 220 (before the closing of categories table):

```typescript
  searchVector: text('search_vector'), // tsvector generated column
```

**Step 3: Add search_vector to locations table definition**

In `itemize-graphql/src/db/schema.ts`, add after line 258 (before the closing of locations table):

```typescript
  searchVector: text('search_vector'), // tsvector generated column
```

**Step 4: Run TypeScript compilation to verify**

Run: `pnpm build`
Working directory: `itemize-graphql`
Expected: Compiles without errors

**Step 5: Commit**

```bash
git add itemize-graphql/src/db/schema.ts
git commit -m "feat(schema): add search_vector columns for FTS"
```

---

## Task 3: Write Failing Tests for FTS Search

**Files:**
- Modify: `itemize-graphql/tests/unit/search.test.ts`

**Step 1: Add test for typo tolerance**

Add after line 178 (after "should not return deleted items" test):

```typescript
    it("should find items with typos via fuzzy matching", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      const { workspace } = await createTestWorkspace({
        name: "Test Workspace",
        createdById: user.id,
      });

      await createTestItem({
        name: "Screwdriver",
        description: "Phillips head screwdriver",
        workspaceId: workspace.id,
        createdById: user.id,
      });

      // Search with typo
      const results = await searchItems("Screwdrivr", workspace.id);

      expect(results).toHaveLength(1);
      expect(results[0].item.name).toBe("Screwdriver");
      expect(results[0].matchType).toBe("fuzzy");
    });

    it("should find items via stemming", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      const { workspace } = await createTestWorkspace({
        name: "Test Workspace",
        createdById: user.id,
      });

      await createTestItem({
        name: "Running shoes",
        description: "Marathon running shoes",
        workspaceId: workspace.id,
        createdById: user.id,
      });

      // Search with different word form
      const results = await searchItems("run", workspace.id);

      expect(results).toHaveLength(1);
      expect(results[0].item.name).toBe("Running shoes");
    });

    it("should rank exact matches higher than fuzzy matches", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      const { workspace } = await createTestWorkspace({
        name: "Test Workspace",
        createdById: user.id,
      });

      await createTestItem({
        name: "Hammer",
        workspaceId: workspace.id,
        createdById: user.id,
      });
      await createTestItem({
        name: "Hammering tool",
        workspaceId: workspace.id,
        createdById: user.id,
      });

      const results = await searchItems("Hammer", workspace.id);

      expect(results.length).toBeGreaterThanOrEqual(2);
      // Exact match should come first
      expect(results[0].item.name).toBe("Hammer");
      expect(results[0].matchType).toBe("exact");
    });

    it("should search by RFID tag", async () => {
      const { user } = await createTestUser({ email: "test@example.com" });
      const { workspace } = await createTestWorkspace({
        name: "Test Workspace",
        createdById: user.id,
      });

      await createTestItem({
        name: "Tagged Item",
        rfidTag: "RFID12345ABC",
        workspaceId: workspace.id,
        createdById: user.id,
      });

      const results = await searchItems("RFID12345", workspace.id);

      expect(results).toHaveLength(1);
      expect(results[0].item.name).toBe("Tagged Item");
    });
```

**Step 2: Run tests to verify they fail**

Run: `pnpm vitest run tests/unit/search.test.ts -t "typos|stemming|fuzzy|RFID"`
Working directory: `itemize-graphql`
Expected: FAIL - matchType property doesn't exist yet

**Step 3: Commit failing tests**

```bash
git add itemize-graphql/tests/unit/search.test.ts
git commit -m "test: add failing tests for FTS search features"
```

---

## Task 4: Implement FTS + Trigram Search in Repository

**Files:**
- Modify: `itemize-graphql/src/repo/search.ts`

**Step 1: Update SearchResultItem type to include matchType**

Replace lines 14-31 with:

```typescript
export type SearchType = "item" | "category" | "location";
export type MatchType = "exact" | "fuzzy";

export interface SearchResultItem {
  type: "item";
  item: Item;
  relevance: number;
  matchType: MatchType;
}

export interface SearchResultCategory {
  type: "category";
  category: Category;
  relevance: number;
  matchType: MatchType;
}

export interface SearchResultLocation {
  type: "location";
  location: Location;
  relevance: number;
  matchType: MatchType;
}

export type SearchResult =
  | SearchResultItem
  | SearchResultCategory
  | SearchResultLocation;

const SIMILARITY_THRESHOLD = 0.3;
```

**Step 2: Rewrite searchItems function with FTS + Trigram**

Replace the `searchItems` function (lines 41-81) with:

```typescript
/**
 * Search items using FTS for exact/stemmed matches and trigram for fuzzy matches
 */
export async function searchItems(
  query: string,
  workspaceId: string,
  limit: number = 10
): Promise<SearchResultItem[]> {
  const db = await getDb();

  const results = await db.execute(sql`
    SELECT 
      items.*,
      ts_rank(search_vector, plainto_tsquery('english', ${query})) as fts_rank,
      similarity(name, ${query}) as trgm_rank,
      CASE 
        WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 'exact'
        ELSE 'fuzzy'
      END as match_type
    FROM items
    WHERE workspace_id = ${workspaceId}
      AND deleted = false
      AND (
        search_vector @@ plainto_tsquery('english', ${query})
        OR similarity(name, ${query}) > ${SIMILARITY_THRESHOLD}
      )
    ORDER BY 
      CASE WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 0 ELSE 1 END,
      GREATEST(
        ts_rank(search_vector, plainto_tsquery('english', ${query})),
        similarity(name, ${query})
      ) DESC
    LIMIT ${limit}
  `);

  return (results.rows as any[]).map((row) => ({
    type: "item" as const,
    item: normalizeTimestampsArray([mapRowToItem(row)])[0],
    relevance: Math.max(Number(row.fts_rank) || 0, Number(row.trgm_rank) || 0),
    matchType: row.match_type as MatchType,
  }));
}

// Helper to map raw row to Item type
function mapRowToItem(row: any): Item {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    asset: row.asset,
    assetType: row.asset_type,
    quantity: row.quantity,
    condition: row.condition,
    rfidTag: row.rfid_tag,
    parentId: row.parent_id,
    favorite: row.favorite,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    accessedAt: row.accessed_at,
    deleted: row.deleted,
    deletedAt: row.deleted_at,
    createdById: row.created_by_id,
    updatedById: row.updated_by_id,
    ownerId: row.owner_id,
    privacy: row.privacy,
    workspaceId: row.workspace_id,
    categoryId: row.category_id,
    locationId: row.location_id,
  };
}
```

**Step 3: Update searchCategories function**

Replace the `searchCategories` function (lines 86-128) with:

```typescript
/**
 * Search categories using FTS + trigram
 */
export async function searchCategories(
  query: string,
  workspaceId: string,
  limit: number = 10
): Promise<SearchResultCategory[]> {
  const db = await getDb();

  const results = await db.execute(sql`
    SELECT 
      categories.*,
      ts_rank(search_vector, plainto_tsquery('english', ${query})) as fts_rank,
      similarity(name, ${query}) as trgm_rank,
      CASE 
        WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 'exact'
        ELSE 'fuzzy'
      END as match_type
    FROM categories
    WHERE workspace_id = ${workspaceId}
      AND deleted = false
      AND (
        search_vector @@ plainto_tsquery('english', ${query})
        OR similarity(name, ${query}) > ${SIMILARITY_THRESHOLD}
      )
    ORDER BY 
      CASE WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 0 ELSE 1 END,
      GREATEST(
        ts_rank(search_vector, plainto_tsquery('english', ${query})),
        similarity(name, ${query})
      ) DESC
    LIMIT ${limit}
  `);

  return (results.rows as any[]).map((row) => ({
    type: "category" as const,
    category: normalizeTimestampsArray([mapRowToCategory(row)])[0],
    relevance: Math.max(Number(row.fts_rank) || 0, Number(row.trgm_rank) || 0),
    matchType: row.match_type as MatchType,
  }));
}

function mapRowToCategory(row: any): Category {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    asset: row.asset,
    assetType: row.asset_type,
    favorite: row.favorite,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    accessedAt: row.accessed_at,
    deleted: row.deleted,
    deletedAt: row.deleted_at,
    createdById: row.created_by_id,
    updatedById: row.updated_by_id,
    ownerId: row.owner_id,
    privacy: row.privacy,
    workspaceId: row.workspace_id,
  };
}
```

**Step 4: Update searchLocations function**

Replace the `searchLocations` function (lines 133-175) with:

```typescript
/**
 * Search locations using FTS + trigram
 */
export async function searchLocations(
  query: string,
  workspaceId: string,
  limit: number = 10
): Promise<SearchResultLocation[]> {
  const db = await getDb();

  const results = await db.execute(sql`
    SELECT 
      locations.*,
      ts_rank(search_vector, plainto_tsquery('english', ${query})) as fts_rank,
      similarity(name, ${query}) as trgm_rank,
      CASE 
        WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 'exact'
        ELSE 'fuzzy'
      END as match_type
    FROM locations
    WHERE workspace_id = ${workspaceId}
      AND deleted = false
      AND (
        search_vector @@ plainto_tsquery('english', ${query})
        OR similarity(name, ${query}) > ${SIMILARITY_THRESHOLD}
      )
    ORDER BY 
      CASE WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 0 ELSE 1 END,
      GREATEST(
        ts_rank(search_vector, plainto_tsquery('english', ${query})),
        similarity(name, ${query})
      ) DESC
    LIMIT ${limit}
  `);

  return (results.rows as any[]).map((row) => ({
    type: "location" as const,
    location: normalizeTimestampsArray([mapRowToLocation(row)])[0],
    relevance: Math.max(Number(row.fts_rank) || 0, Number(row.trgm_rank) || 0),
    matchType: row.match_type as MatchType,
  }));
}

function mapRowToLocation(row: any): Location {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    asset: row.asset,
    assetType: row.asset_type,
    favorite: row.favorite,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    accessedAt: row.accessed_at,
    deleted: row.deleted,
    deletedAt: row.deleted_at,
    createdById: row.created_by_id,
    updatedById: row.updated_by_id,
    ownerId: row.owner_id,
    privacy: row.privacy,
    workspaceId: row.workspace_id,
  };
}
```

**Step 5: Run tests to verify they pass**

Run: `pnpm vitest run tests/unit/search.test.ts`
Working directory: `itemize-graphql`
Expected: All tests pass including new FTS tests

**Step 6: Commit**

```bash
git add itemize-graphql/src/repo/search.ts
git commit -m "feat(search): implement FTS + trigram search"
```

---

## Task 5: Update GraphQL Schema for matchType

**Files:**
- Modify: `itemize-graphql/src/graphql/schema.ts`

**Step 1: Find and update SearchResult types**

Add `matchType` field to ItemSearchResult, CategorySearchResult, and LocationSearchResult types in the schema string. Look for the SearchResult types and add:

```graphql
type ItemSearchResult {
  type: SearchType!
  item: Item!
  relevance: Float!
  matchType: String!
}

type CategorySearchResult {
  type: SearchType!
  category: Category!
  relevance: Float!
  matchType: String!
}

type LocationSearchResult {
  type: SearchType!
  location: Location!
  relevance: Float!
  matchType: String!
}
```

**Step 2: Run backend build to verify**

Run: `pnpm build`
Working directory: `itemize-graphql`
Expected: Compiles without errors

**Step 3: Commit**

```bash
git add itemize-graphql/src/graphql/schema.ts
git commit -m "feat(graphql): add matchType to search results"
```

---

## Task 6: Update GraphQL Resolvers for matchType

**Files:**
- Modify: `itemize-graphql/src/graphql/resolvers.ts`

**Step 1: Update search result mapping in resolvers**

Find the search resolver and ensure it passes through the `matchType` field from the repository results. The resolver should already return what the repo returns, but verify the mapping includes:

```typescript
// In the search resolver result mapping
{
  type: result.type,
  item: result.item,      // or category/location
  relevance: result.relevance,
  matchType: result.matchType,
}
```

**Step 2: Run backend tests**

Run: `pnpm test`
Working directory: `itemize-graphql`
Expected: All tests pass

**Step 3: Commit**

```bash
git add itemize-graphql/src/graphql/resolvers.ts
git commit -m "feat(resolvers): pass matchType through search results"
```

---

## Task 7: Add Debouncing to Frontend Search Page

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/search.tsx`

**Step 1: Add useDebounce hook**

Add after the imports (around line 18):

```typescript
// Debounce hook for search input
function useDebounce<T>(value: T, delay: number): T {
  const [debouncedValue, setDebouncedValue] = React.useState<T>(value);

  React.useEffect(() => {
    const handler = setTimeout(() => {
      setDebouncedValue(value);
    }, delay);

    return () => {
      clearTimeout(handler);
    };
  }, [value, delay]);

  return debouncedValue;
}
```

**Step 2: Update Search component to use debouncing**

Replace lines 39-51 with:

```typescript
function Search() {
  const [searchInput, setSearchInput] = React.useState('');
  const debouncedQuery = useDebounce(searchInput, 300);
  const { activeWorkspace } = useApp();
  const navigate = useNavigate();

  // Use the GraphQL search hook with debounced query
  const { data: searchResults = [], isLoading } = useSearch(
    debouncedQuery,
    activeWorkspace?.id || '',
    {
      enabled: !!activeWorkspace && debouncedQuery.trim().length >= 2,
    }
  );

  // Show typing indicator
  const isTyping = searchInput !== debouncedQuery;
```

**Step 3: Update Input to use searchInput**

Find the Input component and update:

```typescript
<Input
  placeholder="Search by name or description..."
  value={searchInput}
  onChange={e => setSearchInput(e.target.value)}
  className="pl-9 h-11 text-base"
/>
```

**Step 4: Update loading state to include typing**

Find the loading indicator and update to show when typing:

```typescript
{(isLoading || isTyping) ? (
  <TableRow>
    <TableCell colSpan={6} className="h-32 text-center">
      <p className="text-sm text-muted-foreground">Searching...</p>
    </TableCell>
  </TableRow>
) : searchResults.length > 0 ? (
```

**Step 5: Run frontend build**

Run: `pnpm build`
Working directory: `itemize-web`
Expected: Compiles without errors

**Step 6: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/search.tsx
git commit -m "feat(search): add debouncing to search page"
```

---

## Task 8: Update Frontend Search Hook for matchType

**Files:**
- Modify: `itemize-web/src/hooks/search/use-search.ts`

**Step 1: Add matchType to GraphQL query**

Update the SEARCH_QUERY to include matchType in each result type (around lines 9-61):

```graphql
... on ItemSearchResult {
  type
  relevance
  matchType
  item { ... }
}
... on CategorySearchResult {
  type
  relevance
  matchType
  category { ... }
}
... on LocationSearchResult {
  type
  relevance
  matchType
  location { ... }
}
```

**Step 2: Update TypeScript interfaces**

Add `matchType` to each result interface:

```typescript
export interface ItemSearchResult {
  __typename: "ItemSearchResult";
  type: SearchType;
  relevance: number;
  matchType: "exact" | "fuzzy";
  item: { ... };
}

// Same for CategorySearchResult and LocationSearchResult
```

**Step 3: Run frontend build**

Run: `pnpm build`
Working directory: `itemize-web`
Expected: Compiles without errors

**Step 4: Commit**

```bash
git add itemize-web/src/hooks/search/use-search.ts
git commit -m "feat(hooks): add matchType to search results"
```

---

## Task 9: Display Match Type Badge in Search Results

**Files:**
- Modify: `itemize-web/src/routes/_app/_layout/search.tsx`

**Step 1: Add fuzzy match indicator**

In the search results table, after the relevance badge (around line 213-216), add a matchType indicator:

```typescript
<TableCell className="text-right">
  <div className="flex items-center justify-end gap-2">
    {result.matchType === 'fuzzy' && (
      <Badge variant="outline" className="text-xs text-muted-foreground">
        Similar
      </Badge>
    )}
    <Badge variant="secondary" className="tabular-nums">
      {result.relevance.toFixed(2)}
    </Badge>
  </div>
</TableCell>
```

**Step 2: Test manually**

Run: `pnpm dev`
Working directory: `itemize-web`
Expected: Search results show "Similar" badge for fuzzy matches

**Step 3: Commit**

```bash
git add itemize-web/src/routes/_app/_layout/search.tsx
git commit -m "feat(ui): show fuzzy match indicator in search results"
```

---

## Task 10: Final Integration Test

**Files:**
- None (verification only)

**Step 1: Start the dev environment**

Run: `./dev.sh`
Working directory: repo root
Expected: All services start

**Step 2: Test exact match**

1. Navigate to /search
2. Type "Laptop" (assuming you have a laptop item)
3. Expected: Results appear with "exact" match, relevance ~1.0

**Step 3: Test fuzzy match**

1. Type "Laptpo" (typo)
2. Expected: Still finds "Laptop" item with "Similar" badge, lower relevance

**Step 4: Test stemming**

1. Create an item named "Running shoes"
2. Search for "run"
3. Expected: Finds "Running shoes" (stemmed match)

**Step 5: Verify debouncing**

1. Open network tab
2. Type quickly "laptop"
3. Expected: Only 1-2 requests, not 6 (one per keystroke)

**Step 6: Run all backend tests**

Run: `pnpm test`
Working directory: `itemize-graphql`
Expected: All tests pass

**Step 7: Final commit**

```bash
git add -A
git commit -m "feat: complete FTS + trigram search implementation"
```

---

## Summary

| Task | Description | Est. Time |
|------|-------------|-----------|
| 1 | Database migration (pg_trgm, indexes, triggers) | 10 min |
| 2 | Update Drizzle schema | 5 min |
| 3 | Write failing FTS tests | 10 min |
| 4 | Implement FTS + Trigram search | 20 min |
| 5 | Update GraphQL schema | 5 min |
| 6 | Update GraphQL resolvers | 5 min |
| 7 | Add frontend debouncing | 10 min |
| 8 | Update frontend search hook | 5 min |
| 9 | Display match type badge | 5 min |
| 10 | Integration testing | 10 min |

**Total: ~85 minutes**
