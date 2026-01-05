-- =====================================================
-- ADD STOCK STATUS COLUMNS TO items TABLE
-- =====================================================
-- Migration Date: November 18, 2025
-- Purpose: Store stock status information for items
-- =====================================================

-- Add stock status columns to items table
ALTER TABLE items
ADD COLUMN IF NOT EXISTS in_stock_with_us BOOLEAN DEFAULT FALSE;

ALTER TABLE items
ADD COLUMN IF NOT EXISTS in_stock_with_supplier BOOLEAN DEFAULT FALSE;

ALTER TABLE items
ADD COLUMN IF NOT EXISTS stock_quantity INTEGER;

-- Add indexes for faster queries
CREATE INDEX IF NOT EXISTS idx_items_in_stock_with_us 
ON items(in_stock_with_us) 
WHERE in_stock_with_us = true;

CREATE INDEX IF NOT EXISTS idx_items_in_stock_with_supplier 
ON items(in_stock_with_supplier) 
WHERE in_stock_with_supplier = true;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ STOCK STATUS COLUMNS ADDED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 COLUMNS ADDED:';
    RAISE NOTICE '  • in_stock_with_us: BOOLEAN (default: false)';
    RAISE NOTICE '  • in_stock_with_supplier: BOOLEAN (default: false)';
    RAISE NOTICE '  • stock_quantity: INTEGER (nullable)';
    RAISE NOTICE '';
    RAISE NOTICE '✅ RESULT:';
    RAISE NOTICE '  • Items can now track stock status';
    RAISE NOTICE '  • Columns are nullable/defaulted, so existing items are not affected';
    RAISE NOTICE '';
END $$;

