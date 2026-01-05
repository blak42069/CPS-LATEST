-- =====================================================
-- ADD snoozed_until COLUMN TO notifications TABLE
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Support notification snoozing feature
-- =====================================================

-- Add snoozed_until column to notifications table
ALTER TABLE notifications
ADD COLUMN IF NOT EXISTS snoozed_until TIMESTAMP WITH TIME ZONE;

-- Add index for faster queries on snoozed notifications
CREATE INDEX IF NOT EXISTS idx_notifications_snoozed_until
ON notifications(snoozed_until)
WHERE snoozed_until IS NOT NULL;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ snoozed_until COLUMN ADDED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 COLUMN DETAILS:';
    RAISE NOTICE '  • Table: notifications';
    RAISE NOTICE '  • Column: snoozed_until';
    RAISE NOTICE '  • Type: TIMESTAMP WITH TIME ZONE';
    RAISE NOTICE '  • Nullable: YES';
    RAISE NOTICE '';
    RAISE NOTICE '🔧 FEATURE:';
    RAISE NOTICE '  • Notifications can be snoozed for 10 minutes';
    RAISE NOTICE '  • Snoozed notifications hidden from active list';
    RAISE NOTICE '  • Automatically reappear after snooze time';
    RAISE NOTICE '';
END $$;
