-- Fix RLS Policies for merchant_profiles Table
-- Run this in your Supabase SQL Editor to allow the app to read merchant_profiles

-- 1. Check current RLS status
SELECT tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'public' AND tablename = 'merchant_profiles';

-- 2. Drop all existing policies on merchant_profiles
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT policyname
        FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'merchant_profiles'
    LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON merchant_profiles', r.policyname);
    END LOOP;
    RAISE NOTICE '✅ Dropped existing policies on merchant_profiles';
END $$;

-- 3. Grant permissions
GRANT ALL ON TABLE public.merchant_profiles TO authenticated;
GRANT ALL ON TABLE public.merchant_profiles TO anon;
GRANT ALL ON TABLE public.merchant_profiles TO service_role;

-- 4. Disable RLS temporarily (or create permissive policies)
-- Option A: Disable RLS completely (simplest solution)
ALTER TABLE public.merchant_profiles DISABLE ROW LEVEL SECURITY;

-- Option B: If you want to keep RLS enabled, use these permissive policies instead:
-- ALTER TABLE public.merchant_profiles ENABLE ROW LEVEL SECURITY;
-- 
-- -- Allow anyone to read merchant_profiles (for loan applications)
-- CREATE POLICY "Allow read for all authenticated users" ON merchant_profiles
--     FOR SELECT
--     TO authenticated, anon
--     USING (true);
-- 
-- -- Allow merchants to update their own profile
-- CREATE POLICY "Allow update for own profile" ON merchant_profiles
--     FOR UPDATE
--     TO authenticated
--     USING (merchant_id = auth.uid())
--     WITH CHECK (merchant_id = auth.uid());
-- 
-- -- Allow merchants to insert their own profile
-- CREATE POLICY "Allow insert for authenticated users" ON merchant_profiles
--     FOR INSERT
--     TO authenticated
--     WITH CHECK (true);

-- 5. Verify the fix
SELECT 
    'merchant_profiles' as table_name,
    COUNT(*) as record_count
FROM merchant_profiles;

-- 6. Test query (should return data now)
SELECT merchant_id, owner_name, business_name, email 
FROM merchant_profiles 
LIMIT 5;









