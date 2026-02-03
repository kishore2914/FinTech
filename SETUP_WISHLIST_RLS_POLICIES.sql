-- ============================================
-- Fix RLS Policies for wishlist Table for Local Authentication
-- ============================================
-- This script ensures wishlist operations work without RLS errors
-- Since the app uses local authentication (not Supabase auth),
-- we need to disable RLS or use permissive policies
-- Run this in your Supabase SQL Editor

-- Step 1: Drop all existing RLS policies on wishlist table
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop all policies on wishlist table
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'wishlist'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON wishlist', r.policyname);
    END LOOP;

    RAISE NOTICE '✅ All existing policies dropped for wishlist table.';
END $$;

-- Step 2: Disable RLS completely for wishlist table (RECOMMENDED for local auth)
-- This ensures that inserts/updates/deletes are not blocked by auth.uid() being null
DO $$
BEGIN
    ALTER TABLE wishlist DISABLE ROW LEVEL SECURITY;
    RAISE NOTICE '✅ RLS DISABLED for wishlist table.';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error disabling RLS: %', SQLERRM;
END $$;

-- Step 3: Grant all necessary permissions to authenticated, anon, and service_role
-- This ensures that the application can perform operations on the wishlist table
DO $$
BEGIN
    GRANT ALL ON TABLE public.wishlist TO authenticated;
    GRANT ALL ON TABLE public.wishlist TO anon;
    GRANT ALL ON TABLE public.wishlist TO service_role;
    RAISE NOTICE '✅ All permissions granted to authenticated, anon, and service_role for wishlist table.';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error granting permissions: %', SQLERRM;
END $$;

-- Step 4: Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- ============================================
-- Verification
-- ============================================
SELECT
    '✅ Wishlist table' as table_name,
    CASE
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables
WHERE schemaname = 'public' AND tablename = 'wishlist';

SELECT
    '✅ RLS configuration complete!' as status,
    'Wishlist operations can now be performed without errors for all users.' as message;
