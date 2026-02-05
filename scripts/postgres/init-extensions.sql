-- Postgres init script for Itemize
-- This runs once when the container is first created with an empty data volume.
-- It sets up extensions and FTS infrastructure that Drizzle doesn't manage.

-- Enable pg_trgm extension for fuzzy text matching (similarity function)
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Note: The tables (items, categories, locations) are created by Drizzle migrations.
-- This script adds the search_vector columns and triggers AFTER the tables exist.
-- Since this runs before Drizzle migrations on a fresh DB, we need to handle the case
-- where tables don't exist yet. We'll use a DO block that runs after table creation.

-- Create a function that sets up FTS for a table (idempotent)
CREATE OR REPLACE FUNCTION setup_fts_for_table(
    table_name text,
    additional_fields text DEFAULT ''
) RETURNS void AS $$
DECLARE
    column_exists boolean;
    trigger_exists boolean;
    vector_expr text;
BEGIN
    -- Check if search_vector column exists
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND information_schema.columns.table_name = setup_fts_for_table.table_name 
        AND column_name = 'search_vector'
    ) INTO column_exists;
    
    IF NOT column_exists THEN
        EXECUTE format('ALTER TABLE %I ADD COLUMN search_vector tsvector', table_name);
        EXECUTE format('CREATE INDEX %I_search_vector_idx ON %I USING GIN (search_vector)', table_name, table_name);
        EXECUTE format('CREATE INDEX %I_name_trgm_idx ON %I USING GIN (name gin_trgm_ops)', table_name, table_name);
    END IF;
    
    -- Build the vector expression
    vector_expr := format(
        'setweight(to_tsvector(''english'', COALESCE(NEW.name, '''')), ''A'') || ' ||
        'setweight(to_tsvector(''english'', COALESCE(NEW.description, '''')), ''B'')'
    );
    
    -- Add additional fields if specified (e.g., rfid_tag for items)
    IF additional_fields != '' THEN
        vector_expr := vector_expr || ' || ' || additional_fields;
    END IF;
    
    -- Create or replace the trigger function
    EXECUTE format($func$
        CREATE OR REPLACE FUNCTION %I_search_vector_update() RETURNS trigger AS $trigger$
        BEGIN
            NEW.search_vector := %s;
            RETURN NEW;
        END
        $trigger$ LANGUAGE plpgsql
    $func$, table_name, vector_expr);
    
    -- Check if trigger exists
    SELECT EXISTS (
        SELECT 1 FROM pg_trigger 
        WHERE tgname = table_name || '_search_vector_update'
    ) INTO trigger_exists;
    
    IF NOT trigger_exists THEN
        EXECUTE format(
            'CREATE TRIGGER %I_search_vector_update ' ||
            'BEFORE INSERT OR UPDATE ON %I ' ||
            'FOR EACH ROW EXECUTE FUNCTION %I_search_vector_update()',
            table_name, table_name, table_name
        );
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Create an event trigger that runs after tables are created
-- This ensures FTS is set up after Drizzle creates the tables
CREATE OR REPLACE FUNCTION setup_fts_on_table_create() RETURNS event_trigger AS $$
DECLARE
    obj record;
BEGIN
    FOR obj IN SELECT * FROM pg_event_trigger_ddl_commands() WHERE command_tag = 'CREATE TABLE'
    LOOP
        IF obj.object_identity = 'public.items' THEN
            PERFORM setup_fts_for_table('items', 
                'setweight(to_tsvector(''english'', COALESCE(NEW.rfid_tag, '''')), ''A'')');
        ELSIF obj.object_identity = 'public.categories' THEN
            PERFORM setup_fts_for_table('categories');
        ELSIF obj.object_identity = 'public.locations' THEN
            PERFORM setup_fts_for_table('locations');
        END IF;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- Drop and recreate the event trigger (idempotent)
DROP EVENT TRIGGER IF EXISTS fts_setup_trigger;
CREATE EVENT TRIGGER fts_setup_trigger ON ddl_command_end
    WHEN TAG IN ('CREATE TABLE')
    EXECUTE FUNCTION setup_fts_on_table_create();

-- If tables already exist (e.g., DB was migrated before this script existed),
-- set up FTS for them now
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'items') THEN
        PERFORM setup_fts_for_table('items', 
            'setweight(to_tsvector(''english'', COALESCE(NEW.rfid_tag, '''')), ''A'')');
        -- Backfill existing rows
        UPDATE items SET search_vector = 
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B') ||
            setweight(to_tsvector('english', COALESCE(rfid_tag, '')), 'A')
        WHERE search_vector IS NULL;
    END IF;
    
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'categories') THEN
        PERFORM setup_fts_for_table('categories');
        UPDATE categories SET search_vector = 
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B')
        WHERE search_vector IS NULL;
    END IF;
    
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'locations') THEN
        PERFORM setup_fts_for_table('locations');
        UPDATE locations SET search_vector = 
            setweight(to_tsvector('english', COALESCE(name, '')), 'A') ||
            setweight(to_tsvector('english', COALESCE(description, '')), 'B')
        WHERE search_vector IS NULL;
    END IF;
END $$;
