-- =====================================================
-- ADD manufacturer_url COLUMN TO items TABLE
-- =====================================================
-- Migration Date: November 17, 2025
-- Purpose: Store manufacturer website URL for items
-- =====================================================

-- Add manufacturer_url column to items table
ALTER TABLE items
ADD COLUMN IF NOT EXISTS manufacturer_url TEXT;

-- Add index for faster queries (if needed for searching)
-- CREATE INDEX IF NOT EXISTS idx_items_manufacturer_url
-- ON items(manufacturer_url)
-- WHERE manufacturer_url IS NOT NULL;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ manufacturer_url COLUMN ADDED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 COLUMN ADDED:';
    RAISE NOTICE '  • manufacturer_url: TEXT (nullable)';
    RAISE NOTICE '';
    RAISE NOTICE '✅ RESULT:';
    RAISE NOTICE '  • Items can now store manufacturer website URLs';
    RAISE NOTICE '  • Column is nullable, so existing items are not affected';
    RAISE NOTICE '';
END $$;

