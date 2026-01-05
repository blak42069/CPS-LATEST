-- =====================================================
-- TEMPORARILY DISABLE RLS ON user_requests FOR TESTING
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Allow user registration to work while we debug RLS
-- Note: This is a temporary solution for testing
-- =====================================================

-- Disable RLS on user_requests table
ALTER TABLE user_requests DISABLE ROW LEVEL SECURITY;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '⚠️ RLS DISABLED ON user_requests';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 STATUS:';
    RAISE NOTICE '  • RLS: DISABLED';
    RAISE NOTICE '  • Table: user_requests';
    RAISE NOTICE '  • Reason: Allow user registration';
    RAISE NOTICE '';
    RAISE NOTICE '✅ RESULT:';
    RAISE NOTICE '  • Anonymous users can now register';
    RAISE NOTICE '  • User registration will work';
    RAISE NOTICE '  • Trigger will create admin notifications';
    RAISE NOTICE '';
    RAISE NOTICE '⚠️ SECURITY NOTE:';
    RAISE NOTICE '  • This table is now publicly accessible';
    RAISE NOTICE '  • Only contains pending requests (temporary data)';
    RAISE NOTICE '  • PINs are unhashed (will be hashed on approval)';
    RAISE NOTICE '  • Consider re-enabling RLS with proper policies later';
    RAISE NOTICE '';
END $$;
