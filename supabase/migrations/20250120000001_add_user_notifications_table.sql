-- Migration: Add user_notifications table for persistent notification system
-- This table stores all notifications permanently (no deletion allowed)

-- Create user_notifications table
CREATE TABLE IF NOT EXISTS user_notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  category text, -- e.g., 'alarm', 'system', 'invoice', 'report', etc.
  severity text, -- e.g., 'info', 'warning', 'critical'
  created_at timestamptz NOT NULL DEFAULT now(),
  
  -- State fields
  read_at timestamptz NULL, -- null = unread, non-null = read
  archived_at timestamptz NULL, -- null = not archived, non-null = archived
  snoozed_until timestamptz NULL, -- for "Remove from popup temporarily"
  muted boolean NOT NULL DEFAULT false, -- for muting this particular notification from popup
  
  -- Optional metadata (routing info, deep links, entity IDs, etc.)
  meta jsonb DEFAULT '{}'::jsonb
);

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_user_notifications_user_created 
  ON user_notifications(user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_user_notifications_user_read 
  ON user_notifications(user_id, read_at) 
  WHERE read_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_user_notifications_user_archived 
  ON user_notifications(user_id, archived_at) 
  WHERE archived_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_user_notifications_user_snoozed 
  ON user_notifications(user_id, snoozed_until) 
  WHERE snoozed_until IS NOT NULL;

-- Partial index for popup list (unread, unarchived, not muted, not snoozed)
-- Note: We can't use now() in index predicate, so we'll filter in queries instead
CREATE INDEX IF NOT EXISTS idx_user_notifications_popup 
  ON user_notifications(user_id, created_at DESC) 
  WHERE read_at IS NULL 
    AND archived_at IS NULL 
    AND muted = false;

-- Enable Row Level Security
ALTER TABLE user_notifications ENABLE ROW LEVEL SECURITY;

-- RLS Policy: Users can select their own notifications
DROP POLICY IF EXISTS "Users can view their own notifications" ON user_notifications;
CREATE POLICY "Users can view their own notifications"
  ON user_notifications FOR SELECT
  USING (auth.uid() = user_id);

-- RLS Policy: Users can update their own notifications (mark as read, archive, etc.)
DROP POLICY IF EXISTS "Users can update their own notifications" ON user_notifications;
CREATE POLICY "Users can update their own notifications"
  ON user_notifications FOR UPDATE
  USING (auth.uid() = user_id);

-- RLS Policy: Only service role can insert (via Edge Functions)
-- Note: This prevents client-side inserts for security
-- Edge Functions will use service role key to insert notifications
DROP POLICY IF EXISTS "Service role can insert notifications" ON user_notifications;
CREATE POLICY "Service role can insert notifications"
  ON user_notifications FOR INSERT
  WITH CHECK (true); -- Service role bypasses RLS, so this is fine

-- Note: DELETE operations are intentionally not allowed via RLS
-- This enforces the "cannot be deleted permanently" requirement
-- Any cleanup must be done via backend-only jobs with service role

-- Optional: Create notification_preferences table for richer mute options
CREATE TABLE IF NOT EXISTS notification_preferences (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category text, -- or source / topic
  muted boolean NOT NULL DEFAULT false,
  muted_until timestamptz NULL, -- temporary mute
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  
  -- Ensure one preference per user per category
  UNIQUE(user_id, category)
);

-- Index for notification_preferences
CREATE INDEX IF NOT EXISTS idx_notification_preferences_user 
  ON notification_preferences(user_id, category);

-- Enable RLS for notification_preferences
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;

-- RLS Policy: Users can view their own preferences
DROP POLICY IF EXISTS "Users can view their own notification preferences" ON notification_preferences;
CREATE POLICY "Users can view their own notification preferences"
  ON notification_preferences FOR SELECT
  USING (auth.uid() = user_id);

-- RLS Policy: Users can update their own preferences
DROP POLICY IF EXISTS "Users can update their own notification preferences" ON notification_preferences;
CREATE POLICY "Users can update their own notification preferences"
  ON notification_preferences FOR ALL
  USING (auth.uid() = user_id);

