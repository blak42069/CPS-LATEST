-- =====================================================
-- ADD AUTOMATIC NOTIFICATION TRIGGER FOR USER REQUESTS
-- =====================================================
-- Migration Date: November 11, 2025
-- Purpose: Create automatic notifications for admins when users request access
-- =====================================================

-- Function to create notification when user request is created
CREATE OR REPLACE FUNCTION notify_admins_of_new_request()
RETURNS TRIGGER AS $$
DECLARE
    v_admin_record RECORD;
    v_notification_id uuid;
BEGIN
    -- Only notify on INSERT with pending status
    IF TG_OP = 'INSERT' AND NEW.status = 'pending' THEN
        -- Create notification for each admin
        FOR v_admin_record IN 
            SELECT id, email, first_name, last_name
            FROM users
            WHERE is_admin = true
            AND is_active = true
        LOOP
            -- Generate notification ID
            v_notification_id := gen_random_uuid();
            
            -- Insert notification
            INSERT INTO notifications (
                id,
                user_id,
                title,
                message,
                type,
                related_id,
                is_read,
                created_at,
                updated_at
            ) VALUES (
                v_notification_id,
                v_admin_record.id,
                'New User Access Request',
                format('New access request from %s %s (%s)', 
                    NEW.first_name, 
                    NEW.last_name, 
                    NEW.email
                ),
                'user_request',
                NEW.id,
                false,
                NOW(),
                NOW()
            );
            
            -- Log the notification creation
            RAISE NOTICE 'Created notification % for admin % (%)', 
                v_notification_id, 
                v_admin_record.email,
                v_admin_record.first_name;
        END LOOP;
        
        RAISE NOTICE 'Notifications created for new user request: %', NEW.email;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION notify_admins_of_new_request TO authenticated;
GRANT EXECUTE ON FUNCTION notify_admins_of_new_request TO service_role;
GRANT EXECUTE ON FUNCTION notify_admins_of_new_request TO anon;

-- Drop existing trigger if it exists
DROP TRIGGER IF EXISTS trigger_notify_admins_on_user_request ON user_requests;

-- Create trigger on user_requests table
CREATE TRIGGER trigger_notify_admins_on_user_request
    AFTER INSERT ON user_requests
    FOR EACH ROW
    EXECUTE FUNCTION notify_admins_of_new_request();

-- Verification
DO $$
BEGIN
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ NOTIFICATION TRIGGER CREATED';
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '📋 TRIGGER DETAILS:';
    RAISE NOTICE '  • Trigger: trigger_notify_admins_on_user_request';
    RAISE NOTICE '  • Function: notify_admins_of_new_request()';
    RAISE NOTICE '  • Fires: AFTER INSERT on user_requests';
    RAISE NOTICE '  • Action: Creates notifications for all active admins';
    RAISE NOTICE '';
    RAISE NOTICE '🔧 NOTIFICATION TYPE:';
    RAISE NOTICE '  • Type: user_request';
    RAISE NOTICE '  • Title: New User Request';
    RAISE NOTICE '  • Message: New access request from [name] ([email])';
    RAISE NOTICE '';
    RAISE NOTICE '📝 TESTING:';
    RAISE NOTICE '  • Register a new test user';
    RAISE NOTICE '  • Admin should receive notification immediately';
    RAISE NOTICE '  • Check notifications table for admin user';
    RAISE NOTICE '';
END $$;
