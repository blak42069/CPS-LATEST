-- Fix get_quotes_with_items function - add missing columns to GROUP BY clause
-- Error: column "q.doc_number" must appear in the GROUP BY clause or be used in an aggregate function

-- Drop all existing versions of the function with CASCADE
-- This will remove all versions regardless of their parameter signatures
DO $$ 
DECLARE 
    func_record RECORD;
BEGIN
    FOR func_record IN 
        SELECT p.oid::regprocedure as func_sig
        FROM pg_proc p
        JOIN pg_namespace n ON p.pronamespace = n.oid
        WHERE p.proname = 'get_quotes_with_items'
        AND n.nspname = 'public'
    LOOP
        EXECUTE format('DROP FUNCTION IF EXISTS %s CASCADE', func_record.func_sig);
    END LOOP;
END $$;

-- Create the corrected function
CREATE OR REPLACE FUNCTION get_quotes_with_items(p_offset INT DEFAULT 0)
RETURNS TABLE (
    id UUID,
    doc_number TEXT,
    client_id UUID,
    client_name TEXT,
    status TEXT,
    total_amount NUMERIC,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    created_by UUID,
    items JSONB
) 
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        q.id,
        q.doc_number,
        q.client_id,
        c.name as client_name,
        q.status,
        q.total_amount,
        q.created_at,
        q.updated_at,
        q.created_by,
        COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'id', i.id,
                    'description', i.description,
                    'quantity', i.quantity,
                    'unit_price', i.unit_price,
                    'total', i.total,
                    'category', i.category,
                    'subcategory', i.subcategory
                )
                ORDER BY i.created_at
            ) FILTER (WHERE i.id IS NOT NULL),
            '[]'::jsonb
        ) as items
    FROM quotes q
    LEFT JOIN clients c ON q.client_id = c.id
    LEFT JOIN items i ON q.id = i.quote_id
    GROUP BY 
        q.id,
        q.doc_number,
        q.client_id,
        c.name,
        q.status,
        q.total_amount,
        q.created_at,
        q.updated_at,
        q.created_by
    ORDER BY q.created_at DESC
    LIMIT 100
    OFFSET p_offset;
END;
$$;

-- Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION get_quotes_with_items(INT) TO authenticated;
GRANT EXECUTE ON FUNCTION get_quotes_with_items(INT) TO service_role;

-- Add comment
COMMENT ON FUNCTION get_quotes_with_items IS 'Fetches quotes with their associated items in a single query. Fixed GROUP BY clause to include all non-aggregated columns.';
