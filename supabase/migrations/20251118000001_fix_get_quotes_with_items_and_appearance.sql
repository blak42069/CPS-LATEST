-- Fix get_quotes_with_items function - ensure only correct version exists
-- This migration drops all old versions and creates the correct one that calculates total_amount

-- Drop ALL existing versions of get_quotes_with_items function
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

-- Create the correct function that calculates total_amount instead of reading it from table
CREATE OR REPLACE FUNCTION get_quotes_with_items(
    p_start_date TIMESTAMPTZ DEFAULT NULL,
    p_end_date TIMESTAMPTZ DEFAULT NULL,
    p_document_type TEXT DEFAULT NULL,
    p_client_name TEXT DEFAULT NULL,
    p_created_by_user_name TEXT DEFAULT NULL,
    p_created_by_user_id UUID DEFAULT NULL,
    p_limit INT DEFAULT 1000,
    p_offset INT DEFAULT 0
)
RETURNS TABLE (
    id UUID,
    doc_number TEXT,
    cust_code TEXT,
    date TIMESTAMPTZ,
    client_name TEXT,
    client_address TEXT,
    delivery_address TEXT,
    created_by_user_name TEXT,
    created_by_user_id UUID,
    discount NUMERIC,
    remarks TEXT,
    document_type TEXT,
    total_amount NUMERIC,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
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
        q.cust_code,
        q.date,
        q.client_name,
        q.client_address,
        q.delivery_address,
        q.created_by_user_name,
        q.created_by_user_id,
        q.discount,
        q.remarks,
        q.document_type,
        -- Calculate total_amount instead of reading from table
        COALESCE(
            (SELECT SUM(qi.quantity * qi.unit_price) 
             FROM quote_items qi 
             WHERE qi.quote_id = q.id), 
            0
        ) - COALESCE(q.discount, 0) as total_amount,
        q.created_at,
        q.updated_at,
        COALESCE(
            jsonb_agg(
                jsonb_build_object(
                    'id', qi.id,
                    'item_code', qi.item_code,
                    'description', qi.description,
                    'quantity', qi.quantity,
                    'unit_price', qi.unit_price,
                    'profit_margin_percentage', COALESCE(qi.profit_margin_percentage, 0),
                    'total', qi.quantity * qi.unit_price * (1 + COALESCE(qi.profit_margin_percentage, 0) / 100)
                )
                ORDER BY qi.created_at
            ) FILTER (WHERE qi.id IS NOT NULL),
            '[]'::jsonb
        ) as items
    FROM quotes q
    LEFT JOIN quote_items qi ON q.id = qi.quote_id
    WHERE 
        (p_start_date IS NULL OR q.date >= p_start_date)
        AND (p_end_date IS NULL OR q.date <= p_end_date)
        AND (p_document_type IS NULL OR q.document_type = p_document_type)
        AND (p_client_name IS NULL OR q.client_name ILIKE '%' || p_client_name || '%')
        AND (p_created_by_user_name IS NULL OR q.created_by_user_name = p_created_by_user_name)
        AND (p_created_by_user_id IS NULL OR q.created_by_user_id = p_created_by_user_id)
    GROUP BY 
        q.id,
        q.doc_number,
        q.cust_code,
        q.date,
        q.client_name,
        q.client_address,
        q.delivery_address,
        q.created_by_user_name,
        q.created_by_user_id,
        q.discount,
        q.remarks,
        q.document_type,
        q.created_at,
        q.updated_at
    ORDER BY q.date DESC, q.created_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION get_quotes_with_items(
    TIMESTAMPTZ, TIMESTAMPTZ, TEXT, TEXT, TEXT, UUID, INT, INT
) TO authenticated;
GRANT EXECUTE ON FUNCTION get_quotes_with_items(
    TIMESTAMPTZ, TIMESTAMPTZ, TEXT, TEXT, TEXT, UUID, INT, INT
) TO service_role;

-- Add comment
COMMENT ON FUNCTION get_quotes_with_items IS 'Fetches quotes with their associated items. Calculates total_amount from quote_items. Supports date filtering, document type filtering, and other filters.';

-- Fix appearance_settings layout_density constraint
-- Add check constraint for layout_density if it doesn't exist
DO $$
BEGIN
    -- Drop existing constraint if it exists (might have wrong values)
    IF EXISTS (
        SELECT 1 FROM pg_constraint 
        WHERE conname = 'appearance_settings_layout_density_check'
    ) THEN
        ALTER TABLE appearance_settings 
        DROP CONSTRAINT appearance_settings_layout_density_check;
    END IF;
    
    -- Add correct constraint
    ALTER TABLE appearance_settings 
    ADD CONSTRAINT appearance_settings_layout_density_check 
    CHECK (layout_density IN ('compact', 'standard', 'comfortable'));
END $$;

