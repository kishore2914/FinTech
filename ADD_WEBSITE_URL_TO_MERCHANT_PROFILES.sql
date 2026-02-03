-- Add website_url column to merchant_profiles table if it doesn't exist
-- Run this in your Supabase SQL Editor

DO $$
BEGIN
    -- Check if website_url column exists
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'merchant_profiles' 
        AND column_name = 'website_url'
    ) THEN
        -- Add website_url column
        ALTER TABLE public.merchant_profiles 
        ADD COLUMN website_url TEXT;
        
        RAISE NOTICE '✅ Added website_url column to merchant_profiles';
    ELSE
        RAISE NOTICE 'ℹ️ website_url column already exists in merchant_profiles';
    END IF;
END $$;

-- Verify the column was added
SELECT 
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'merchant_profiles'
    AND column_name = 'website_url';









