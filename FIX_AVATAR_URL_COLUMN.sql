-- Fix avatar_url column in users table
-- This ensures the users table has the avatar_url column
-- Run this in your Supabase SQL Editor

-- Step 1: Check if users table exists and has avatar_url column
DO $$
BEGIN
    -- Check if users table exists
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) THEN
        -- Create users table if it doesn't exist
        CREATE TABLE public.users (
            id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
            email TEXT UNIQUE NOT NULL,
            full_name TEXT,
            phone TEXT,
            address TEXT,
            avatar_url TEXT,
            role TEXT DEFAULT 'user',
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
        );
        RAISE NOTICE '✅ Created users table with avatar_url column';
    ELSE
        -- Check if avatar_url column exists
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'users' 
            AND column_name = 'avatar_url'
        ) THEN
            -- Add avatar_url column if it doesn't exist
            ALTER TABLE public.users 
            ADD COLUMN avatar_url TEXT;
            RAISE NOTICE '✅ Added avatar_url column to users table';
        ELSE
            RAISE NOTICE '✅ avatar_url column already exists';
        END IF;
    END IF;
END $$;

-- Step 2: Verify the column exists
SELECT 
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'public' 
    AND table_name = 'users'
    AND column_name IN ('id', 'email', 'full_name', 'phone', 'address', 'avatar_url')
ORDER BY column_name;

-- Step 3: Grant permissions
GRANT ALL ON TABLE public.users TO authenticated;
GRANT ALL ON TABLE public.users TO anon;
GRANT ALL ON TABLE public.users TO service_role;

SELECT 
    '✅ Users table is ready for avatar_url updates' as status,
    '✅ Profile image uploads should now work!' as message;

