-- Add address_type column to addresses table (if it doesn't exist)
-- Run this in your Supabase SQL Editor if you want to use address_type

-- Check if column exists and add it if it doesn't
DO $$
BEGIN
    -- Check if address_type column exists
    IF NOT EXISTS (
        SELECT 1 
        FROM information_schema.columns 
        WHERE table_schema = 'public' 
        AND table_name = 'addresses' 
        AND column_name = 'address_type'
    ) THEN
        -- Add address_type column
        ALTER TABLE public.addresses 
        ADD COLUMN address_type VARCHAR(20) DEFAULT 'home' 
        CHECK (address_type IN ('home', 'work', 'other'));
        
        RAISE NOTICE '✅ Added address_type column to addresses table';
    ELSE
        RAISE NOTICE 'ℹ️ address_type column already exists';
    END IF;
END $$;

-- Verification
SELECT 
    '✅ addresses table is ready' as status,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'addresses' 
            AND column_name = 'address_type'
        ) 
        THEN 'address_type column exists'
        ELSE 'address_type column does not exist (optional)'
    END as address_type_status;



















