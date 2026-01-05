-- Create appearance_settings table
-- This migration creates the appearance_settings table with proper schema
-- Run this in Supabase SQL Editor or via migration system

-- Create the appearance_settings table
CREATE TABLE IF NOT EXISTS appearance_settings (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  theme_mode TEXT NOT NULL DEFAULT 'dark',
  primary_color TEXT NOT NULL DEFAULT '#FF9800',
  accent_color TEXT NOT NULL DEFAULT '#2196F3',
  font_size NUMERIC NOT NULL DEFAULT 14.0 CHECK (font_size >= 8.0 AND font_size <= 24.0),
  layout_density TEXT NOT NULL DEFAULT 'standard',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id)
);

-- Add check constraint if it doesn't exist (for existing tables)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint 
    WHERE conname = 'appearance_settings_font_size_check'
  ) THEN
    ALTER TABLE appearance_settings 
    ADD CONSTRAINT appearance_settings_font_size_check 
    CHECK (font_size >= 8.0 AND font_size <= 24.0);
  END IF;
END $$;

-- Create index on user_id
CREATE INDEX IF NOT EXISTS idx_appearance_settings_user_id 
  ON appearance_settings(user_id);

-- Enable RLS
ALTER TABLE appearance_settings ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if they exist (to avoid conflicts)
DROP POLICY IF EXISTS "Users can view their own appearance settings" ON appearance_settings;
DROP POLICY IF EXISTS "Users can insert their own appearance settings" ON appearance_settings;
DROP POLICY IF EXISTS "Users can update their own appearance settings" ON appearance_settings;
DROP POLICY IF EXISTS "Users can delete their own appearance settings" ON appearance_settings;

-- Create RLS policies
CREATE POLICY "Users can view their own appearance settings"
  ON appearance_settings FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own appearance settings"
  ON appearance_settings FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own appearance settings"
  ON appearance_settings FOR UPDATE
  USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own appearance settings"
  ON appearance_settings FOR DELETE
  USING (auth.uid() = user_id);

-- Create updated_at trigger function if it doesn't exist
CREATE OR REPLACE FUNCTION update_appearance_settings_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Drop and recreate trigger
DROP TRIGGER IF EXISTS update_appearance_settings_updated_at_trigger ON appearance_settings;

CREATE TRIGGER update_appearance_settings_updated_at_trigger
  BEFORE UPDATE ON appearance_settings
  FOR EACH ROW
  EXECUTE FUNCTION update_appearance_settings_updated_at();

-- Fix color columns if they exist as INTEGER (migration from old schema)
DO $$
BEGIN
  -- Check and fix primary_color column
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public'
    AND table_name = 'appearance_settings' 
    AND column_name = 'primary_color' 
    AND data_type = 'integer'
  ) THEN
    ALTER TABLE appearance_settings 
    ALTER COLUMN primary_color TYPE TEXT USING primary_color::text;
    RAISE NOTICE 'Fixed primary_color column type from INTEGER to TEXT';
  END IF;

  -- Check and fix accent_color column
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_schema = 'public'
    AND table_name = 'appearance_settings' 
    AND column_name = 'accent_color' 
    AND data_type = 'integer'
  ) THEN
    ALTER TABLE appearance_settings 
    ALTER COLUMN accent_color TYPE TEXT USING accent_color::text;
    RAISE NOTICE 'Fixed accent_color column type from INTEGER to TEXT';
  END IF;
END $$;

