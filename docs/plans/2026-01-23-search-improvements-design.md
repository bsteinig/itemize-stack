# Search Improvements Design

**Date:** 2026-01-23  
**Status:** Approved  
**Goal:** Improve search relevance with typo tolerance, stemming, and multi-word flexibility using PostgreSQL-native solutions.

## Problem Statement

Current search uses SQL `LIKE` with `%query%` patterns, which:
- Cannot use indexes (full table scans)
- Has no typo tolerance ("screwdrivr" won't match "screwdriver")
- Has no stemming ("running" won't match "run")
- Has inconsistent case sensitivity between search endpoints

## Chosen Approach: PostgreSQL FTS + Trigram

Combine PostgreSQL full-text search for structured queries with trigram similarity for fuzzy matching.

### Why This Approach

| Alternative | Reason Not Chosen |
|-------------|-------------------|
| FTS only | No typo tolerance |
| External search (Meilisearch) | Adds infrastructure complexity |
| Client-side (Fuse.js) | Doesn't scale, data must be loaded upfront |

## Database Changes

### 1. Enable pg_trgm Extension

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;
```

### 2. Add Search Vector Columns

**Items** (trigger-based due to metadata relationship):

```sql
ALTER TABLE items ADD COLUMN search_vector tsvector;
```

**Categories & Locations** (generated columns):

```sql
ALTER TABLE categories ADD COLUMN search_vector tsvector
  GENERATED ALWAYS AS (
    setweight(to_tsvector('english', coalesce(name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(description, '')), 'B')
  ) STORED;

ALTER TABLE locations ADD COLUMN search_vector tsvector
  GENERATED ALWAYS AS (
    setweight(to_tsvector('english', coalesce(name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(description, '')), 'B')
  ) STORED;
```

### 3. Items Search Vector Trigger

Includes name, description, RFID/NFC tags, and metadata values:

```sql
CREATE OR REPLACE FUNCTION items_update_search_vector() 
RETURNS trigger AS $$
DECLARE
  metadata_text TEXT;
BEGIN
  -- Aggregate all metadata text values for this item
  SELECT string_agg(value_text, ' ')
  INTO metadata_text
  FROM metadata
  WHERE item_id = NEW.id;

  -- Build the search vector with weights
  NEW.search_vector := 
    setweight(to_tsvector('english', coalesce(NEW.name, '')), 'A') ||
    setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
    setweight(to_tsvector('english', coalesce(NEW.rfid_tag, '')), 'C') ||
    setweight(to_tsvector('english', coalesce(NEW.nfc_tag, '')), 'C') ||
    setweight(to_tsvector('english', coalesce(metadata_text, '')), 'D');
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER items_search_vector_update
  BEFORE INSERT OR UPDATE ON items
  FOR EACH ROW EXECUTE FUNCTION items_update_search_vector();
```

### 4. Metadata Sync Trigger

Updates item search vector when metadata changes:

```sql
CREATE OR REPLACE FUNCTION metadata_update_item_search() 
RETURNS trigger AS $$
BEGIN
  UPDATE items SET updated_at = NOW() 
  WHERE id = COALESCE(NEW.item_id, OLD.item_id);
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER metadata_search_update
  AFTER INSERT OR UPDATE OR DELETE ON metadata
  FOR EACH ROW EXECUTE FUNCTION metadata_update_item_search();
```

### 5. Indexes

```sql
-- GIN indexes for full-text search
CREATE INDEX items_search_idx ON items USING GIN(search_vector);
CREATE INDEX categories_search_idx ON categories USING GIN(search_vector);
CREATE INDEX locations_search_idx ON locations USING GIN(search_vector);

-- GIN trigram indexes for fuzzy name matching
CREATE INDEX items_name_trgm_idx ON items USING GIN(name gin_trgm_ops);
CREATE INDEX categories_name_trgm_idx ON categories USING GIN(name gin_trgm_ops);
CREATE INDEX locations_name_trgm_idx ON locations USING GIN(name gin_trgm_ops);
```

### Weight Hierarchy

| Weight | Field | Priority |
|--------|-------|----------|
| A | Name | Highest |
| B | Description | High |
| C | RFID/NFC tags | Medium |
| D | Metadata values | Low |

## Query Implementation

### Two-Pass Search Strategy

1. **Primary:** Full-text search with `ts_rank()` for exact/stemmed matches
2. **Fallback:** Trigram similarity (>0.3) for fuzzy/typo matches

```typescript
// src/repo/search.ts
export async function searchItems(
  query: string,
  workspaceId: string,
  limit: number = 20
): Promise<ItemSearchResult[]> {
  const db = getDb();
  
  const results = await db.execute(sql`
    SELECT 
      id,
      name,
      description,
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
        OR similarity(name, ${query}) > 0.3
      )
    ORDER BY 
      CASE WHEN search_vector @@ plainto_tsquery('english', ${query}) THEN 0 ELSE 1 END,
      GREATEST(
        ts_rank(search_vector, plainto_tsquery('english', ${query})),
        similarity(name, ${query})
      ) DESC
    LIMIT ${limit}
  `);
  
  return results.rows.map(row => ({
    item: mapRowToItem(row),
    matchType: row.match_type as 'exact' | 'fuzzy',
    relevance: Math.max(row.fts_rank, row.trgm_rank)
  }));
}
```

### Expected Behavior

| Query | FTS Matches | Trigram Fallback |
|-------|-------------|------------------|
| "screwdriver" | "screwdriver", "screwdrivers" | Not needed |
| "screwdrivr" | None | "screwdriver" (~0.7) |
| "phone charger" | Items with both words | Partial matches |
| "running" | "run", "ran", "running" | Not needed |

## Frontend Changes

### 1. Add Debouncing to Search Page

```typescript
// src/routes/_app/_layout/search.tsx
const [searchInput, setSearchInput] = React.useState('');
const debouncedQuery = useDebounce(searchInput, 300);

const { data: searchResults } = useSearch({
  query: debouncedQuery,
  workspaceId,
});
```

### 2. Minimum Query Length

```typescript
// In useSearch hook
enabled: query.trim().length >= 2,
```

### 3. Match Type Indicator

```tsx
{result.matchType === 'fuzzy' && (
  <Badge variant="secondary">Similar match</Badge>
)}
```

### 4. Autocomplete Component

New component: `src/components/search-autocomplete.tsx`

- Shows top 5 results as user types (200ms debounce)
- Popover dropdown with entity icons
- "See all results" link to full search page
- Can be placed in header for global access

## Implementation Plan

| Order | Task | Complexity | Files |
|-------|------|------------|-------|
| 1 | Enable pg_trgm extension | Trivial | Migration |
| 2 | Add search_vector columns | Low | schema.ts, Migration |
| 3 | Create GIN indexes | Low | Migration |
| 4 | Create triggers for items + metadata | Medium | Migration |
| 5 | Backfill search vectors | Low | Migration |
| 6 | Update search repository | Medium | src/repo/search.ts |
| 7 | Add debouncing to search page | Low | search.tsx |
| 8 | Build SearchAutocomplete | Medium | New component |
| 9 | Update tests | Medium | tests/unit/search.test.ts |

## Performance Expectations

| Metric | Before | After |
|--------|--------|-------|
| Query time (1k items) | ~50-100ms | ~5-15ms |
| Query time (10k items) | ~200-500ms | ~10-30ms |
| Typo tolerance | None | Yes |
| Stemming | None | Yes (English) |
| Index overhead | 0 | ~10-20% per table |

## Rollback Plan

If issues arise:
1. Drop search_vector columns
2. Drop indexes and triggers
3. Revert repository code to LIKE-based queries

## Open Questions

- Should autocomplete be in the global header or just on the search page?
- Should we track popular searches for future suggestions feature?
- Do we need multi-language stemming support?
