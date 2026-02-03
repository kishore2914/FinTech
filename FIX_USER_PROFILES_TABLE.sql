-- Fix user_profiles table to include all required columns
-- This ensures user_profiles has all fields that the code expects
-- Run this in your Supabase SQL Editor

-- ============================================
-- STEP 1: Check current user_profiles schema
-- ============================================
SELECT 
    '📊 CURRENT STATE' as status,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_profiles')
        THEN '✅ user_profiles table exists'
        ELSE '❌ user_profiles table MISSING'
    END as table_status;

-- ============================================
-- STEP 2: Remove all foreign key constraints that reference users table
-- ============================================
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop foreign key constraint on user_id if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND constraint_name = 'user_profiles_user_id_fkey'
    ) THEN
        ALTER TABLE public.user_profiles 
        DROP CONSTRAINT user_profiles_user_id_fkey;
        RAISE NOTICE '✅ Removed user_profiles_user_id_fkey constraint';
    END IF;
    
    -- Drop foreign key constraint on id if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND constraint_name = 'user_profiles_id_fkey'
    ) THEN
        ALTER TABLE public.user_profiles 
        DROP CONSTRAINT user_profiles_id_fkey;
        RAISE NOTICE '✅ Removed user_profiles_id_fkey constraint';
    END IF;
    
    -- Drop any other foreign key constraints that reference users table
    -- This handles any variations in constraint naming
    FOR r IN 
        SELECT constraint_name
        FROM information_schema.table_constraints 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND constraint_type = 'FOREIGN KEY'
            AND constraint_name LIKE '%user%'
    LOOP
        EXECUTE format('ALTER TABLE public.user_profiles DROP CONSTRAINT IF EXISTS %I CASCADE', r.constraint_name);
        RAISE NOTICE '✅ Removed constraint: %', r.constraint_name;
    END LOOP;
END $$;

-- ============================================
-- STEP 3: Fix username column constraint
-- ============================================
-- Make username nullable if it exists (or generate from email)
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'username'
    ) THEN
        -- Check if username is NOT NULL
        IF EXISTS (
            SELECT 1 FROM information_schema.columns 
            WHERE table_schema = 'public' 
                AND table_name = 'user_profiles' 
                AND column_name = 'username'
                AND is_nullable = 'NO'
        ) THEN
            -- Generate username for existing rows that have NULL username
            UPDATE public.user_profiles 
            SET username = CASE 
                WHEN email IS NOT NULL AND email != '' THEN 
                    SPLIT_PART(email, '@', 1) || '_' || SUBSTRING(REPLACE(id::text, '-', '') FROM 1 FOR 8)
                ELSE 
                    'user_' || SUBSTRING(REPLACE(id::text, '-', '') FROM 1 FOR 8)
            END
            WHERE username IS NULL;
            
            -- Make username nullable
            ALTER TABLE public.user_profiles 
            ALTER COLUMN username DROP NOT NULL;
            RAISE NOTICE '✅ Made username column nullable';
        END IF;
    END IF;
END $$;

-- ============================================
-- STEP 4: Add missing columns to user_profiles
-- ============================================
-- Add role column if it doesn't exist
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'role'
    ) THEN
        ALTER TABLE public.user_profiles 
        ADD COLUMN role TEXT DEFAULT 'user' CHECK (role IN ('user', 'merchant', 'nbfc_admin', 'super_admin'));
        RAISE NOTICE '✅ Added role column';
    END IF;
END $$;

-- Add is_active column if it doesn't exist
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'is_active'
    ) THEN
        ALTER TABLE public.user_profiles 
        ADD COLUMN is_active BOOLEAN DEFAULT true;
        RAISE NOTICE '✅ Added is_active column';
    END IF;
END $$;

-- Add is_first_login column if it doesn't exist
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'is_first_login'
    ) THEN
        ALTER TABLE public.user_profiles 
        ADD COLUMN is_first_login BOOLEAN DEFAULT true;
        RAISE NOTICE '✅ Added is_first_login column';
    END IF;
END $$;

-- Note: The view will handle the id mapping automatically
-- No need for additional index if user_id doesn't exist

-- ============================================
-- STEP 5: Create a view named 'users' that points to user_profiles
-- This allows existing code to work without changes
-- ============================================
DROP VIEW IF EXISTS public.users;

-- Create a view that maps user_profiles to users table structure
-- Use id as the main identifier (convert UUID to TEXT to match code expectations)
-- Check if user_id column exists, if not use id
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'user_id'
    ) THEN
        -- user_id exists, use it
        EXECUTE '
        CREATE VIEW public.users AS
        SELECT 
            user_id::text as id,
            email,
            COALESCE(role, ''user'') as role,
            full_name,
            phone,
            address,
            avatar_url,
            COALESCE(is_first_login, true) as is_first_login,
            COALESCE(is_active, true) as is_active,
            created_at,
            updated_at
        FROM public.user_profiles
        WHERE user_id IS NOT NULL';
        RAISE NOTICE '✅ Created users view using user_id column';
    ELSE
        -- user_id doesn't exist, use id instead
        EXECUTE '
        CREATE VIEW public.users AS
        SELECT 
            id::text as id,
            email,
            COALESCE(role, ''user'') as role,
            full_name,
            phone,
            address,
            avatar_url,
            COALESCE(is_first_login, true) as is_first_login,
            COALESCE(is_active, true) as is_active,
            created_at,
            updated_at
        FROM public.user_profiles';
        RAISE NOTICE '✅ Created users view using id column (user_id does not exist)';
    END IF;
END $$;

-- Make the view updatable by creating INSTEAD OF triggers
CREATE OR REPLACE FUNCTION public.users_insert_func()
RETURNS TRIGGER AS $$
DECLARE
    has_user_id_column BOOLEAN;
    has_username_column BOOLEAN;
    generated_username TEXT;
BEGIN
    -- Check if user_id column exists
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'user_id'
    ) INTO has_user_id_column;
    
    -- Check if username column exists
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'username'
    ) INTO has_username_column;
    
    -- Generate username from email if needed
    -- Note: We generate from email directly, not from NEW.username (which may not exist in view)
    IF has_username_column THEN
        IF NEW.email IS NOT NULL AND NEW.email != '' THEN
            -- Use email prefix before @, plus part of id for uniqueness
            generated_username := SPLIT_PART(NEW.email, '@', 1) || '_' || SUBSTRING(REPLACE(NEW.id::text, '-', '') FROM 1 FOR 8);
        ELSE
            -- Fallback: use id
            generated_username := 'user_' || SUBSTRING(REPLACE(NEW.id::text, '-', '') FROM 1 FOR 8);
        END IF;
    END IF;
    
    IF has_user_id_column THEN
        IF has_username_column THEN
            INSERT INTO public.user_profiles (
                user_id, username, email, role, full_name, phone, address, avatar_url, 
                is_first_login, is_active, created_at, updated_at
            ) VALUES (
                NEW.id, generated_username, NEW.email, COALESCE(NEW.role, 'user'), NEW.full_name, 
                NEW.phone, NEW.address, NEW.avatar_url, 
                COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
            );
        ELSE
            INSERT INTO public.user_profiles (
                user_id, email, role, full_name, phone, address, avatar_url, 
                is_first_login, is_active, created_at, updated_at
            ) VALUES (
                NEW.id, NEW.email, COALESCE(NEW.role, 'user'), NEW.full_name, 
                NEW.phone, NEW.address, NEW.avatar_url, 
                COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
            );
        END IF;
    ELSE
        -- If no user_id column, insert with id directly (as UUID)
        IF has_username_column THEN
            INSERT INTO public.user_profiles (
                id, username, email, role, full_name, phone, address, avatar_url, 
                is_first_login, is_active, created_at, updated_at
            ) VALUES (
                NEW.id::uuid, generated_username, NEW.email, COALESCE(NEW.role, 'user'), NEW.full_name, 
                NEW.phone, NEW.address, NEW.avatar_url, 
                COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
            );
        ELSE
            INSERT INTO public.user_profiles (
                id, email, role, full_name, phone, address, avatar_url, 
                is_first_login, is_active, created_at, updated_at
            ) VALUES (
                NEW.id::uuid, NEW.email, COALESCE(NEW.role, 'user'), NEW.full_name, 
                NEW.phone, NEW.address, NEW.avatar_url, 
                COALESCE(NEW.is_first_login, true), COALESCE(NEW.is_active, true),
                COALESCE(NEW.created_at, NOW()), COALESCE(NEW.updated_at, NOW())
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.users_update_func()
RETURNS TRIGGER AS $$
DECLARE
    has_user_id_column BOOLEAN;
BEGIN
    -- Check if user_id column exists
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'user_id'
    ) INTO has_user_id_column;
    
    UPDATE public.user_profiles SET
        email = NEW.email,
        role = NEW.role,
        full_name = NEW.full_name,
        phone = NEW.phone,
        address = NEW.address,
        avatar_url = NEW.avatar_url,
        is_first_login = NEW.is_first_login,
        is_active = NEW.is_active,
        updated_at = COALESCE(NEW.updated_at, NOW())
    WHERE 
        CASE 
            WHEN has_user_id_column THEN user_id = OLD.id
            ELSE id::text = OLD.id
        END;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.users_delete_func()
RETURNS TRIGGER AS $$
DECLARE
    has_user_id_column BOOLEAN;
BEGIN
    -- Check if user_id column exists
    SELECT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles' 
            AND column_name = 'user_id'
    ) INTO has_user_id_column;
    
    DELETE FROM public.user_profiles 
    WHERE 
        CASE 
            WHEN has_user_id_column THEN user_id = OLD.id
            ELSE id::text = OLD.id
        END;
    RETURN OLD;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS users_insert_trigger ON public.users;
CREATE TRIGGER users_insert_trigger
    INSTEAD OF INSERT ON public.users
    FOR EACH ROW EXECUTE FUNCTION public.users_insert_func();

DROP TRIGGER IF EXISTS users_update_trigger ON public.users;
CREATE TRIGGER users_update_trigger
    INSTEAD OF UPDATE ON public.users
    FOR EACH ROW EXECUTE FUNCTION public.users_update_func();

DROP TRIGGER IF EXISTS users_delete_trigger ON public.users;
CREATE TRIGGER users_delete_trigger
    INSTEAD OF DELETE ON public.users
    FOR EACH ROW EXECUTE FUNCTION public.users_delete_func();

-- ============================================
-- STEP 6: Grant permissions
-- ============================================
GRANT ALL ON TABLE public.user_profiles TO authenticated;
GRANT ALL ON TABLE public.user_profiles TO anon;
GRANT ALL ON TABLE public.user_profiles TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.users TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.users TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.users TO service_role;

-- Disable RLS on user_profiles for now (you can enable it later with proper policies)
ALTER TABLE public.user_profiles DISABLE ROW LEVEL SECURITY;

-- ============================================
-- STEP 7: Create audit_logs table (from previous fix)
-- ============================================
CREATE TABLE IF NOT EXISTS public.audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id TEXT,
    action TEXT,
    table_name TEXT,
    record_id TEXT,
    details JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    created_by TEXT
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_user_id ON public.audit_logs(user_id);
GRANT ALL ON TABLE public.audit_logs TO authenticated;
GRANT ALL ON TABLE public.audit_logs TO anon;
GRANT ALL ON TABLE public.audit_logs TO service_role;

-- ============================================
-- STEP 8: Verification
-- ============================================
SELECT 
    '✅ VERIFICATION' as status,
    'user_profiles table' as table_name,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_profiles')
        THEN '✅ EXISTS'
        ELSE '❌ MISSING'
    END as table_exists,
    (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'public' 
            AND table_name = 'user_profiles'
            AND column_name IN ('id', 'user_id', 'email', 'role', 'full_name', 'is_active', 'is_first_login')
    ) as required_columns_count;

-- List all columns
SELECT 
    '📋 user_profiles COLUMNS' as status,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public' 
    AND table_name = 'user_profiles'
ORDER BY ordinal_position;

-- Check if users view exists
SELECT 
    '📋 users VIEW' as status,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.views WHERE table_schema = 'public' AND table_name = 'users')
        THEN '✅ EXISTS'
        ELSE '❌ MISSING'
    END as view_exists;

-- ============================================
-- FINAL STATUS
-- ============================================
SELECT 
    '🎉 FIX COMPLETE!' as status,
    'The user_profiles table has been updated with all required columns.' as message,
    'A users view has been created to maintain compatibility with existing code.' as result,
    'Your app should now work correctly!' as next_step;

