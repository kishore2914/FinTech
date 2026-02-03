-- Fix users table for avatar_url updates
-- This ensures the users table structure is correct
-- Run this in your Supabase SQL Editor

-- Step 1: Check if users is a table or view
DO $$
DECLARE
    is_view BOOLEAN;
    is_table BOOLEAN;
BEGIN
    -- Check if users is a view
    SELECT EXISTS (
        SELECT 1 FROM information_schema.views 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
    ) INTO is_view;
    
    -- Check if users is a table
    SELECT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'users'
        AND table_type = 'BASE TABLE'
    ) INTO is_table;
    
    IF is_view THEN
        RAISE NOTICE '⚠️ users is a VIEW, not a table. Checking underlying structure...';
        
        -- If it's a view, we need to update the underlying table
        -- Check if user_profiles table exists
        IF EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = 'user_profiles'
        ) THEN
            -- Ensure user_profiles has avatar_url column
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'avatar_url'
            ) THEN
                ALTER TABLE public.user_profiles 
                ADD COLUMN avatar_url TEXT;
                RAISE NOTICE '✅ Added avatar_url to user_profiles table';
            END IF;
            
            -- Check if user_profiles uses 'id' or 'user_id'
            IF EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'user_id'
            ) THEN
                RAISE NOTICE '✅ user_profiles has user_id column';
            ELSE
                RAISE NOTICE '✅ user_profiles uses id column (not user_id)';
            END IF;
        END IF;
    ELSIF is_table THEN
        RAISE NOTICE '✅ users is a TABLE';
        
        -- Ensure users table has avatar_url column
        IF NOT EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
            AND table_name = 'users' 
            AND column_name = 'avatar_url'
        ) THEN
            ALTER TABLE public.users 
            ADD COLUMN avatar_url TEXT;
            RAISE NOTICE '✅ Added avatar_url column to users table';
        END IF;
    ELSE
        RAISE NOTICE '⚠️ users table/view does not exist. Creating it...';
        
        -- Create users table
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
    END IF;
END $$;

-- Step 2: Show current structure
SELECT 
    'Current users structure:' as info,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.views WHERE table_schema = 'public' AND table_name = 'users')
        THEN 'VIEW'
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users' AND table_type = 'BASE TABLE')
        THEN 'TABLE'
        ELSE 'NOT FOUND'
    END as type;

-- Step 3: Grant permissions
GRANT ALL ON TABLE public.users TO authenticated;
GRANT ALL ON TABLE public.users TO anon;
GRANT ALL ON TABLE public.users TO service_role;

-- Grant permissions on user_profiles if it exists
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' 
        AND table_name = 'user_profiles'
    ) THEN
        GRANT ALL ON TABLE public.user_profiles TO authenticated;
        GRANT ALL ON TABLE public.user_profiles TO anon;
        GRANT ALL ON TABLE public.user_profiles TO service_role;
    END IF;
END $$;

SELECT 
    '✅ Users table/view is ready for avatar_url updates' as status,
    '✅ Try uploading a profile image now!' as message;

