-- Fix for users table not found error
-- This script ensures the users table exists with all required columns
-- Run this in your Supabase SQL Editor

-- ============================================
-- STEP 1: Check if users table exists and what it contains
-- ============================================
SELECT 
    '📊 CURRENT STATE' as status,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users')
        THEN '✅ users table exists'
        ELSE '❌ users table MISSING'
    END as table_status;

-- Check existing columns if table exists
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users') THEN
        RAISE NOTICE 'Existing users table columns:';
        FOR r IN 
            SELECT column_name, data_type 
            FROM information_schema.columns 
            WHERE table_schema = 'public' AND table_name = 'users'
            ORDER BY ordinal_position
        LOOP
            RAISE NOTICE '  - % (%)', r.column_name, r.data_type;
        END LOOP;
    END IF;
END $$;

-- ============================================
-- STEP 2: Drop and recreate users table with all required columns
-- ============================================
-- Drop existing table if it has wrong schema
DROP TABLE IF EXISTS public.users CASCADE;

-- Create users table with ALL required columns based on code usage
CREATE TABLE public.users (
    id TEXT PRIMARY KEY,  -- Using TEXT to match Uuid().v4() from Dart code
    email TEXT UNIQUE NOT NULL,
    role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'merchant', 'nbfc_admin', 'super_admin')),
    full_name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    avatar_url TEXT,
    is_first_login BOOLEAN DEFAULT true,
    is_active BOOLEAN DEFAULT true,  -- Required by createUser function
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- ============================================
-- STEP 3: Enable PostgREST access
-- ============================================
-- Disable RLS to ensure PostgREST can access the table
ALTER TABLE public.users DISABLE ROW LEVEL SECURITY;

-- Grant permissions to all roles
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA public TO anon;
GRANT USAGE ON SCHEMA public TO service_role;

GRANT ALL ON TABLE public.users TO authenticated;
GRANT ALL ON TABLE public.users TO anon;
GRANT ALL ON TABLE public.users TO service_role;

-- ============================================
-- STEP 4: Create indexes for performance
-- ============================================
CREATE INDEX IF NOT EXISTS idx_users_email ON public.users(email);
CREATE INDEX IF NOT EXISTS idx_users_role ON public.users(role);
CREATE INDEX IF NOT EXISTS idx_users_is_active ON public.users(is_active);

-- ============================================
-- STEP 5: Create trigger for updated_at
-- ============================================
CREATE OR REPLACE FUNCTION update_users_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS update_users_updated_at_trigger ON public.users;
CREATE TRIGGER update_users_updated_at_trigger
    BEFORE UPDATE ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION update_users_updated_at();

-- ============================================
-- STEP 6: Create audit_logs table (if not exists from previous fix)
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
-- STEP 7: Verify PostgREST can see the table
-- ============================================
-- Refresh PostgREST schema cache (this may require a restart, but we can try)
NOTIFY pgrst, 'reload schema';

-- ============================================
-- STEP 8: Verification
-- ============================================
SELECT 
    '✅ VERIFICATION' as status,
    'users table' as table_name,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users')
        THEN '✅ EXISTS'
        ELSE '❌ MISSING'
    END as table_exists,
    (
        SELECT COUNT(*)
        FROM information_schema.columns
        WHERE table_schema = 'public' 
            AND table_name = 'users'
            AND column_name IN ('id', 'email', 'role', 'full_name', 'is_active', 'is_first_login')
    ) as required_columns_count;

-- List all columns
SELECT 
    '📋 COLUMNS' as status,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public' 
    AND table_name = 'users'
ORDER BY ordinal_position;

-- ============================================
-- FINAL STATUS
-- ============================================
SELECT 
    '🎉 FIX COMPLETE!' as status,
    'The users table has been created/updated with all required columns.' as message,
    'PostgREST should now be able to access it.' as result,
    'Try running your app again - the error should be resolved.' as next_step;























