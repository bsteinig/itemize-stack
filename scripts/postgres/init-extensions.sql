-- Postgres init script for Itemize
-- This runs once when the container is first created with an empty data volume.
-- It installs extensions that Drizzle doesn't manage.
--
-- IMPORTANT: Do NOT create columns, GIN indexes, trigram indexes, or triggers here.
-- All search infrastructure (search_vector columns, GIN/trigram indexes, FTS triggers)
-- is managed by Drizzle migrations. Adding them here causes conflicts because the
-- event trigger fires during Drizzle's CREATE TABLE, pre-empting later Drizzle
-- ALTER TABLE migrations that don't use IF NOT EXISTS.

-- Extensions: pg_trgm (required), pg_textsearch (optional, PG17+)
CREATE EXTENSION IF NOT EXISTS pg_trgm;

DO $$
BEGIN
  CREATE EXTENSION IF NOT EXISTS pg_textsearch;
  RAISE NOTICE 'pg_textsearch extension installed successfully';
EXCEPTION WHEN OTHERS THEN
  RAISE NOTICE 'pg_textsearch not available (expected on PG < 17): %', SQLERRM;
END;
$$;

-- BM25 indexes (optional, requires pg_textsearch on PG17+)
-- Drizzle doesn't manage these, so we handle them here.
-- Event trigger: create BM25 indexes reactively when Drizzle creates tables.
CREATE OR REPLACE FUNCTION setup_bm25_on_table_create() RETURNS event_trigger AS $$
DECLARE
    obj record;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_textsearch') THEN
        RETURN;
    END IF;

    FOR obj IN SELECT * FROM pg_event_trigger_ddl_commands() WHERE command_tag = 'CREATE TABLE'
    LOOP
        IF obj.object_identity IN ('public.items', 'public.categories', 'public.locations') THEN
            BEGIN
                DECLARE
                    tbl text := split_part(obj.object_identity, '.', 2);
                BEGIN
                    EXECUTE format(
                        'CREATE INDEX IF NOT EXISTS %I ON %I USING bm25(name) WITH (text_config=''english'')',
                        tbl || '_bm25_idx', tbl
                    );
                END;
            EXCEPTION WHEN OTHERS THEN
                RAISE NOTICE 'BM25 index creation skipped for %: %', obj.object_identity, SQLERRM;
            END;
        END IF;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

DROP EVENT TRIGGER IF EXISTS fts_setup_trigger;
CREATE EVENT TRIGGER fts_setup_trigger ON ddl_command_end
    WHEN TAG IN ('CREATE TABLE')
    EXECUTE FUNCTION setup_bm25_on_table_create();

-- If tables already exist, attempt BM25 indexes now.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_textsearch') THEN
        RAISE NOTICE 'pg_textsearch not available - BM25 indexes skipped';
        RETURN;
    END IF;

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
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'BM25 index creation failed: % - using ts_rank fallback', SQLERRM;
END;
$$;
