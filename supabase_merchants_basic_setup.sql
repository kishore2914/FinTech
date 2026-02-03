-- Basic Merchants Table Setup
-- Run this in your Supabase SQL Editor to ensure the merchants table has the required columns

-- Create merchants table if it doesn't exist
CREATE TABLE IF NOT EXISTS merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT NOT NULL,
    business_nam TEXT,
    business_type TEXT,
    email TEXT,
    name TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Add any missing columns if they don't exist
DO $$ 
BEGIN
    -- Add business_nam column if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'merchants' AND column_name = 'business_nam') THEN
        ALTER TABLE merchants ADD COLUMN business_nam TEXT;
    END IF;
    
    -- Add business_type column if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'merchants' AND column_name = 'business_type') THEN
        ALTER TABLE merchants ADD COLUMN business_type TEXT;
    END IF;
    
    -- Add email column if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'merchants' AND column_name = 'email') THEN
        ALTER TABLE merchants ADD COLUMN email TEXT;
    END IF;
    
    -- Add name column if it doesn't exist
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'merchants' AND column_name = 'name') THEN
        ALTER TABLE merchants ADD COLUMN name TEXT;
    END IF;
END $$;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_merchants_user_id ON merchants(user_id);

-- Grant permissions
GRANT ALL ON merchants TO authenticated;
GRANT ALL ON merchants TO anon;

-- Test the table structure
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'merchants' 
ORDER BY ordinal_position;























