-- =====================================================
-- FIX TYPE CASTING IN approve_user_request FUNCTION
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Fix type casting error in approve_user_request function
-- Issue: auth_id column is UUID, comparisons need to match types
-- Fix: Remove unnecessary casts, keep UUID as UUID
-- =====================================================

-- Drop and recreate the approve_user_request function with proper type casting
CREATE OR REPLACE FUNCTION approve_user_request(
    p_request_id uuid,
    p_admin_id uuid
)
RETURNS jsonb AS $$
DECLARE
    v_request RECORD;
    v_auth_user_id uuid;
    v_new_user_id uuid;
    v_result jsonb;
    v_orphaned_auth RECORD;
BEGIN
    -- Get the user request
    SELECT * INTO v_request
    FROM user_requests
    WHERE id = p_request_id;
    
    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'User request not found'
        );
    END IF;
    
    -- Check if request is already processed
    IF v_request.status != 'pending' THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', format('Request already %s', v_request.status)
        );
    END IF;
    
    -- Check if user already exists in public.users
    SELECT id INTO v_new_user_id
    FROM users
    WHERE email = v_request.email;
    
    IF FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error', 'User already exists in users table'
        );
    END IF;
    
    -- Check for orphaned auth user (exists in auth.users but not in public.users)
    SELECT id INTO v_auth_user_id
    FROM auth.users
    WHERE email = v_request.email
    AND NOT EXISTS (
        SELECT 1 FROM users WHERE auth_id = auth.users.id
    );
    
    IF FOUND THEN
        -- Use existing auth user ID
        RAISE NOTICE 'Found orphaned auth user: %', v_auth_user_id;
    ELSE
        -- No auth user exists, will be created by app
        v_auth_user_id := NULL;
        RAISE NOTICE 'No auth user found, app will create one';
    END IF;
    
    -- Generate new user ID
    v_new_user_id := gen_random_uuid();
    
    -- Insert into users table (using service_role context)
    -- CRITICAL FIX: Keep auth_id as UUID (column is UUID type)
    INSERT INTO users (
        id,
        first_name,
        last_name,
        email,
        pin,
        auth_id,
        is_admin,
        is_active,
        failed_attempts,
        is_locked,
        created_at,
        updated_at
    ) VALUES (
        v_new_user_id,
        v_request.first_name,
        v_request.last_name,
        v_request.email,
        v_request.pin,
        v_auth_user_id,  -- FIXED: Keep as UUID (no cast needed)
        false,
        true,
        0,
        false,
        NOW(),
        NOW()
    );
    
    -- Update request status
    UPDATE user_requests
    SET 
        status = 'approved',
        updated_at = NOW()
    WHERE id = p_request_id;
    
    -- Create notification for the approved user (if they exist in users table)
    -- Note: Using 'info' type as it's a standard notification type
    BEGIN
        INSERT INTO notifications (
            id,
            user_id,
            title,
            message,
            type,
            is_read,
            created_at,
            updated_at
        ) VALUES (
            gen_random_uuid(),
            v_new_user_id,
            'Access Approved',
            'Your access request has been approved. You can now log in to the system.',
            'info',
            false,
            NOW(),
            NOW()
        );
    EXCEPTION WHEN OTHERS THEN
        -- If notification fails, log it but don't fail the approval
        RAISE NOTICE 'Warning: Failed to create notification: %', SQLERRM;
    END;
    
    -- Log the approval
    INSERT INTO audit_logs (
        id,
        table_name,
        operation,
        record_id,
        old_data,
        new_data,
        changed_by,
        changed_at,
        created_at
    ) VALUES (
        gen_random_uuid(),
        'user_requests',
        'UPDATE',
        p_request_id,
        jsonb_build_object('status', 'pending'),
        jsonb_build_object('status', 'approved', 'user_id', v_new_user_id),
        p_admin_id,
        NOW(),
        NOW()
    );
    
    -- Return success
    RETURN jsonb_build_object(
        'success', true,
        'user_id', v_new_user_id,
        'auth_id', v_auth_user_id,
        'email', v_request.email,
        'message', 'User approved successfully'
    );
    
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Error in approve_user_request: %', SQLERRM;
    RETURN jsonb_build_object(
        'success', false,
        'error', SQLERRM,
        'detail', SQLSTATE
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permissions
GRANT EXECUTE ON FUNCTION approve_user_request TO authenticated;
GRANT EXECUTE ON FUNCTION approve_user_request TO service_role;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ approve_user_request FUNCTION FIXED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '🔧 FIX APPLIED:';
    RAISE NOTICE '  • Fixed type casting: auth_id column is UUID';
    RAISE NOTICE '  • Removed unnecessary ::text cast';
    RAISE NOTICE '  • UUID to UUID comparison (no cast needed)';
    RAISE NOTICE '';
    RAISE NOTICE '📝 READY TO TEST:';
    RAISE NOTICE '  • Approve test@cprotections.co.za';
    RAISE NOTICE '  • Should now succeed without type casting errors';
    RAISE NOTICE '';
END $$;
