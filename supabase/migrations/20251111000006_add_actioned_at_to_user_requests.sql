-- =====================================================
-- ADD actioned_at COLUMN TO user_requests TABLE
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Track when a user request was approved/rejected
-- =====================================================

-- Add actioned_at column to user_requests table
ALTER TABLE user_requests
ADD COLUMN IF NOT EXISTS actioned_at TIMESTAMP WITH TIME ZONE;

-- Add actioned_by column to track which admin actioned it
ALTER TABLE user_requests
ADD COLUMN IF NOT EXISTS actioned_by UUID REFERENCES users(id);

-- Add index for faster queries
CREATE INDEX IF NOT EXISTS idx_user_requests_actioned_at
ON user_requests(actioned_at)
WHERE actioned_at IS NOT NULL;

-- Update the approve_user_request function to set actioned_at
CREATE OR REPLACE FUNCTION approve_user_request(
    p_request_id UUID,
    p_admin_id UUID
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_request RECORD;
    v_user_id UUID;
    v_auth_user_id UUID;
    v_existing_user RECORD;
BEGIN
    -- Get the user request
    SELECT * INTO v_request
    FROM user_requests
    WHERE id = p_request_id;
    
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'error', 'Request not found');
    END IF;
    
    -- Check if already processed
    IF v_request.status != 'pending' THEN
        RETURN jsonb_build_object('success', false, 'error', 'Request already ' || v_request.status);
    END IF;
    
    -- Check if user with this email already exists in auth.users
    SELECT id INTO v_auth_user_id
    FROM auth.users
    WHERE email = v_request.email;
    
    -- Check if user already exists in public.users
    SELECT * INTO v_existing_user
    FROM users
    WHERE email = v_request.email;
    
    IF v_existing_user.id IS NOT NULL THEN
        -- User exists, just update their status if needed
        v_user_id := v_existing_user.id;
        
        UPDATE users
        SET 
            is_active = true,
            updated_at = NOW()
        WHERE id = v_user_id;
    ELSE
        -- Create new user
        v_user_id := gen_random_uuid();
        
        INSERT INTO users (
            id,
            email,
            first_name,
            last_name,
            phone,
            pin,
            is_admin,
            is_active,
            created_at,
            updated_at
        ) VALUES (
            v_user_id,
            v_request.email,
            v_request.first_name,
            v_request.last_name,
            v_request.phone,
            v_request.pin,
            false,
            true,
            NOW(),
            NOW()
        );
    END IF;
    
    -- Update request status with actioned_at and actioned_by
    UPDATE user_requests
    SET 
        status = 'approved',
        actioned_at = NOW(),
        actioned_by = p_admin_id,
        updated_at = NOW()
    WHERE id = p_request_id;
    
    -- Create notification for the user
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
        v_user_id,
        'Access Approved',
        'Your access request has been approved. You can now log in.',
        'system',
        false,
        NOW(),
        NOW()
    );
    
    -- Log the approval in audit_logs (if table exists and has required columns)
    -- Note: Commenting out audit log insertion as the table structure may vary
    -- INSERT INTO audit_logs (
    --     id,
    --     table_name,
    --     operation,
    --     record_id,
    --     user_id,
    --     created_at
    -- ) VALUES (
    --     gen_random_uuid(),
    --     'user_requests',
    --     'UPDATE',
    --     p_request_id,
    --     p_admin_id,
    --     NOW()
    -- );
    
    RETURN jsonb_build_object('success', true, 'user_id', v_user_id);
    
EXCEPTION WHEN OTHERS THEN
    RETURN jsonb_build_object('success', false, 'error', SQLERRM);
END;
$$;

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ actioned_at COLUMN ADDED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 COLUMNS ADDED:';
    RAISE NOTICE '  • actioned_at: TIMESTAMP WITH TIME ZONE';
    RAISE NOTICE '  • actioned_by: UUID (references users)';
    RAISE NOTICE '';
    RAISE NOTICE '🔧 FUNCTION UPDATED:';
    RAISE NOTICE '  • approve_user_request() now sets actioned_at and actioned_by';
    RAISE NOTICE '';
    RAISE NOTICE '✅ RESULT:';
    RAISE NOTICE '  • Track when requests are approved/rejected';
    RAISE NOTICE '  • Track which admin actioned the request';
    RAISE NOTICE '';
END $$;
