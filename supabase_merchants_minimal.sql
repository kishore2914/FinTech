-- Minimal Merchants Table Setup
-- Run this in your Supabase SQL Editor to create the most basic merchants table

-- Drop existing merchants table if it exists (be careful if you have data!)
DROP TABLE IF EXISTS merchants CASCADE;

-- Create the most basic merchants table with only essential columns
CREATE TABLE merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create index for performance
CREATE INDEX idx_merchants_user_id ON merchants(user_id);

-- Grant permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;























