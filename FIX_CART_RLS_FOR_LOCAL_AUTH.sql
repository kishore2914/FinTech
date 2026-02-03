-- Fix RLS Policies for Cart Table for Local Authentication
-- This script ensures cart operations work without RLS errors for all users
-- Run this in your Supabase SQL Editor

-- Step 1: Drop all existing RLS policies on cart table
DO $$
DECLARE
    r RECORD;
BEGIN
    -- Drop all policies on cart table
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'cart'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON cart', r.policyname);
    END LOOP;

    RAISE NOTICE 'All existing policies dropped for cart table.';
END $$;

-- Step 2: Disable RLS completely for cart table (RECOMMENDED for local auth)
-- This ensures that inserts/updates/deletes are not blocked by auth.uid() being null
DO $$
BEGIN
    ALTER TABLE cart DISABLE ROW LEVEL SECURITY;
    RAISE NOTICE 'RLS DISABLED for cart table.';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error disabling RLS: %', SQLERRM;
END $$;

-- Step 3: Grant all necessary permissions to authenticated, anon, and service_role
-- This ensures that the application can perform operations on the cart table
DO $$
BEGIN
    GRANT ALL ON TABLE public.cart TO authenticated;
    GRANT ALL ON TABLE public.cart TO anon;
    GRANT ALL ON TABLE public.cart TO service_role;
    RAISE NOTICE 'All permissions granted to authenticated, anon, and service_role for cart table.';
EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE 'Error granting permissions: %', SQLERRM;
END $$;

-- Step 4: Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- Step 5: Verification
SELECT
    '✅ Cart table' as table_name,
    CASE
        WHEN rowsecurity = true THEN 'RLS ENABLED'
        ELSE 'RLS DISABLED ✅'
    END as rls_status
FROM pg_tables
WHERE schemaname = 'public' AND tablename = 'cart';

SELECT
    '✅ RLS configuration complete!' as status,
    'Cart operations can now be performed without errors for all users.' as message;

