-- Create exec function for dynamic SQL execution
-- This function allows the app to execute SQL dynamically (used by some services)
-- WARNING: This function has SECURITY DEFINER, use with caution

-- Drop existing function if it exists
DROP FUNCTION IF EXISTS exec(text);

-- Create the exec function
CREATE OR REPLACE FUNCTION exec(sql text)
RETURNS void AS $$
BEGIN
  EXECUTE sql;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, extensions;

-- Grant execute permission to authenticated users
GRANT EXECUTE ON FUNCTION exec(text) TO authenticated;

-- Note: This function should be used carefully as it allows dynamic SQL execution
-- It's primarily used by the appearance_settings_service to create tables if they don't exist

