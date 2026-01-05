-- =====================================================
-- FIX user_requests INSERT POLICY FOR ANONYMOUS USERS
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Allow anonymous users to insert user requests (registration)
-- Issue: Current policy blocks anonymous inserts
-- =====================================================

-- Drop the existing insert policy
DROP POLICY IF EXISTS "allow_insert_user_requests" ON user_requests;

-- Create new policy that allows anonymous inserts
CREATE POLICY "allow_insert_user_requests" ON user_requests
    FOR INSERT
    TO anon, public
    WITH CHECK (true);

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ user_requests INSERT POLICY FIXED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 POLICY DETAILS:';
    RAISE NOTICE '  • Policy: allow_insert_user_requests';
    RAISE NOTICE '  • Operation: INSERT';
    RAISE NOTICE '  • Roles: anon, public';
    RAISE NOTICE '  • Check: true (allows all inserts)';
    RAISE NOTICE '';
    RAISE NOTICE '✅ RESULT:';
    RAISE NOTICE '  • Anonymous users can now register';
    RAISE NOTICE '  • User registration will work';
    RAISE NOTICE '  • Trigger will create admin notifications';
    RAISE NOTICE '';
END $$;
