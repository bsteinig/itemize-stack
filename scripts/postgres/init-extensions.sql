-- Postgres init script for Itemize
-- This runs once when the container is first created with an empty data volume.
-- It sets up extensions and FTS/BM25 infrastructure that Drizzle doesn't manage.

-- Migration: Add BM25 search support with graceful fallback
-- This migration attempts to install pg_textsearch extension and create BM25 indexes.
-- If the extension is not available (e.g., PostgreSQL < 17), the migration will not fail,
-- and the application will fall back to the existing ts_rank + pg_trgm approach.

-- Step 1: Install required extensions
-- pg_trgm for fuzzy/trigram matching (required)
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- pg_textsearch for BM25 (PostgreSQL 17+ only, optional)
-- Wrapped in DO block because CREATE EXTENSION IF NOT EXISTS still fails
-- if the extension control file is missing (PG < 17).
DO $$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_textsearch;
  RAISE NOTICE 'pg_textsearch extension installed successfully';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'pg_textsearch not available (expected on PG < 17): %', SQLERRM;
END;
$$;

-- Note: The tables (items, categories, locations) are created by Drizzle migrations.
-- The steps below use IF NOT EXISTS / IF EXISTS guards so this script is safe to
-- re-run and also safe when tables haven't been created yet.

-- Create an event trigger that runs after tables are created
-- This ensures FTS columns, indexes, and BM25 indexes are set up after Drizzle creates the tables
CREATE OR REPLACE FUNCTION setup_search_on_table_create() RETURNS event_trigger AS $$
DECLARE
    obj record;
BEGIN
    FOR obj IN SELECT * FROM pg_event_trigger_ddl_commands() WHERE command_tag = 'CREATE TABLE'
    LOOP
        IF obj.object_identity = 'public.items' THEN
            -- search_vector generated column
            EXECUTE $sql$
                ALTER TABLE items
                  ADD COLUMN IF NOT EXISTS search_vector tsvector
                  GENERATED ALWAYS AS (
                    setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
                    setweight(to_tsvector('english', COALESCE(description, '')), 'B') ||
                    setweight(to_tsvector('english', COALESCE(rfid_tag, '')), 'C')
                  ) STORED
            $sql$;
            EXECUTE 'CREATE INDEX IF NOT EXISTS items_search_vector_idx ON items USING gin(search_vector)';
            EXECUTE 'CREATE INDEX IF NOT EXISTS items_name_trgm_idx ON items USING gin(name gin_trgm_ops)';

        ELSIF obj.object_identity = 'public.categories' THEN
            EXECUTE $sql$
                ALTER TABLE categories
                  ADD COLUMN IF NOT EXISTS search_vector tsvector
                  GENERATED ALWAYS AS (
                    setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
                    setweight(to_tsvector('english', COALESCE(description, '')), 'B')
                  ) STORED
            $sql$;
            EXECUTE 'CREATE INDEX IF NOT EXISTS categories_search_vector_idx ON categories USING gin(search_vector)';
            EXECUTE 'CREATE INDEX IF NOT EXISTS categories_name_trgm_idx ON categories USING gin(name gin_trgm_ops)';

        ELSIF obj.object_identity = 'public.locations' THEN
            EXECUTE $sql$
                ALTER TABLE locations
                  ADD COLUMN IF NOT EXISTS search_vector tsvector
                  GENERATED ALWAYS AS (
                    setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
                    setweight(to_tsvector('english', COALESCE(description, '')), 'B')
                  ) STORED
            $sql$;
            EXECUTE 'CREATE INDEX IF NOT EXISTS locations_search_vector_idx ON locations USING gin(search_vector)';
            EXECUTE 'CREATE INDEX IF NOT EXISTS locations_name_trgm_idx ON locations USING gin(name gin_trgm_ops)';
        END IF;

        -- Attempt BM25 indexes for newly created tables
        IF obj.object_identity IN ('public.items', 'public.categories', 'public.locations') THEN
            BEGIN
                IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_textsearch') THEN
                    DECLARE
                        tbl text := split_part(obj.object_identity, '.', 2);
                    BEGIN
                        EXECUTE format(
                            'CREATE INDEX IF NOT EXISTS %I ON %I USING bm25(name) WITH (text_config=''english'')',
                            tbl || '_bm25_idx', tbl
                        );
                    END;
                END IF;
            EXCEPTION WHEN OTHERS THEN
                RAISE NOTICE 'BM25 index creation skipped for %: %', obj.object_identity, SQLERRM;
            END;
        END IF;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- Drop and recreate the event trigger (idempotent)
DROP EVENT TRIGGER IF EXISTS fts_setup_trigger;
CREATE EVENT TRIGGER fts_setup_trigger ON ddl_command_end
    WHEN TAG IN ('CREATE TABLE')
    EXECUTE FUNCTION setup_search_on_table_create();

-- If tables already exist (e.g., DB was migrated before this script ran),
-- set up search infrastructure now.

-- Step 2: Add search_vector tsvector generated columns for FTS fallback
-- These are used when BM25 is not available
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'items') THEN
        ALTER TABLE items
          ADD COLUMN IF NOT EXISTS search_vector tsvector
          GENERATED ALWAYS AS (
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B') ||
            setweight(to_tsvector('english', COALESCE(rfid_tag, '')), 'C')
          ) STORED;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'categories') THEN
        ALTER TABLE categories
          ADD COLUMN IF NOT EXISTS search_vector tsvector
          GENERATED ALWAYS AS (
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B')
          ) STORED;
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'locations') THEN
        ALTER TABLE locations
          ADD COLUMN IF NOT EXISTS search_vector tsvector
          GENERATED ALWAYS AS (
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B')
          ) STORED;
    END IF;
END $$;

-- Steps 3-5: Create search indexes on tables IF they already exist.
-- On a fresh deploy, tables won't exist yet — the event trigger above handles
-- that case by creating indexes when Drizzle's CREATE TABLE runs.
-- These steps only matter when the init script re-runs after tables were already
-- created (e.g., volume was wiped but DB was previously migrated).
DO $$
BEGIN
    -- Step 3: GIN indexes for FTS fallback (ts_rank)
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'items') THEN
        CREATE INDEX IF NOT EXISTS items_search_vector_idx ON items USING gin(search_vector);
        CREATE INDEX IF NOT EXISTS items_name_trgm_idx ON items USING gin(name gin_trgm_ops);
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'categories') THEN
        CREATE INDEX IF NOT EXISTS categories_search_vector_idx ON categories USING gin(search_vector);
        CREATE INDEX IF NOT EXISTS categories_name_trgm_idx ON categories USING gin(name gin_trgm_ops);
    END IF;

    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'locations') THEN
        CREATE INDEX IF NOT EXISTS locations_search_vector_idx ON locations USING gin(search_vector);
        CREATE INDEX IF NOT EXISTS locations_name_trgm_idx ON locations USING gin(name gin_trgm_ops);
    END IF;

    -- Step 5: BM25 indexes (pg_textsearch required)
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_textsearch') THEN
        IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'items') THEN
            EXECUTE 'CREATE INDEX IF NOT EXISTS items_bm25_idx ON items USING bm25(name) WITH (text_config=''english'')';
        END IF;
        IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'categories') THEN
            EXECUTE 'CREATE INDEX IF NOT EXISTS categories_bm25_idx ON categories USING bm25(name) WITH (text_config=''english'')';
        END IF;
        IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'locations') THEN
            EXECUTE 'CREATE INDEX IF NOT EXISTS locations_bm25_idx ON locations USING bm25(name) WITH (text_config=''english'')';
        END IF;
        RAISE NOTICE 'BM25 indexes created successfully';
    ELSE
        RAISE NOTICE 'pg_textsearch extension not available - BM25 indexes skipped, using ts_rank fallback';
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Failed to create search indexes: % - event trigger will handle them on table creation', SQLERRM;
END;
$$;
