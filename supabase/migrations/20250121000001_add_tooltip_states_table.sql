-- Migration: Add tooltip_states table for managing permission-based tooltips
-- This table tracks which tooltips have been shown to users based on their permissions

-- Create tooltip_states table
CREATE TABLE IF NOT EXISTS tooltip_states (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  
  -- JSON array of permission IDs for which tooltips have been shown
  shown_tooltip_ids jsonb DEFAULT '[]'::jsonb,
  
  -- Timestamp when tooltips were last checked for new permissions
  last_permission_check timestamptz NOT NULL DEFAULT now(),
  
  -- JSON object mapping permission IDs to when they were first shown
  tooltip_shown_dates jsonb DEFAULT '{}'::jsonb,
  
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  
  -- Ensure one tooltip state per user
  UNIQUE(user_id)
);

-- Create index for performance
CREATE INDEX IF NOT EXISTS idx_tooltip_states_user_id 
  ON tooltip_states(user_id);

-- Create index on shown_tooltip_ids for faster lookups
CREATE INDEX IF NOT EXISTS idx_tooltip_states_shown_ids 
  ON tooltip_states USING GIN (shown_tooltip_ids);

-- Enable Row Level Security
ALTER TABLE tooltip_states ENABLE ROW LEVEL SECURITY;

-- RLS Policy: Users can view their own tooltip state
DROP POLICY IF EXISTS "Users can view their own tooltip state" ON tooltip_states;
CREATE POLICY "Users can view their own tooltip state"
  ON tooltip_states FOR SELECT
  USING (auth.uid() = user_id);

-- RLS Policy: Users can update their own tooltip state
DROP POLICY IF EXISTS "Users can update their own tooltip state" ON tooltip_states;
CREATE POLICY "Users can update their own tooltip state"
  ON tooltip_states FOR ALL
  USING (auth.uid() = user_id);

-- Create function to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION update_tooltip_states_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to automatically update updated_at
DROP TRIGGER IF EXISTS trigger_update_tooltip_states_updated_at ON tooltip_states;
CREATE TRIGGER trigger_update_tooltip_states_updated_at
  BEFORE UPDATE ON tooltip_states
  FOR EACH ROW
  EXECUTE FUNCTION update_tooltip_states_updated_at();

