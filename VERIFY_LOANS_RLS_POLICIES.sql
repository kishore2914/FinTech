-- Verify RLS Policies for loans table
-- Run this to check if your INSERT policies are set up correctly

-- Check if RLS is enabled
SELECT 
    'RLS Status' as check_type,
    relforcerowsecurity as rls_enabled,
    CASE 
        WHEN relforcerowsecurity THEN '✅ RLS is ENABLED'
        ELSE '❌ RLS is DISABLED'
    END as status
FROM pg_class 
WHERE relname = 'loans' 
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');

-- Check all INSERT policies
SELECT 
    'INSERT Policies' as check_type,
    policyname,
    roles::text as roles,
    CASE 
        WHEN roles::text LIKE '%authenticated%' THEN '✅ Authenticated users can insert'
        WHEN roles::text LIKE '%anon%' THEN '✅ Anonymous users can insert'
        ELSE '⚠️ Unknown role'
    END as status
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans' 
    AND cmd = 'INSERT'
ORDER BY policyname;

-- Count policies by type
SELECT 
    'Policy Summary' as check_type,
    cmd as operation,
    COUNT(*) as policy_count,
    string_agg(DISTINCT roles::text, ', ') as roles
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans'
GROUP BY cmd
ORDER BY cmd;

-- If you see 0 INSERT policies, run QUICK_FIX_LOANS_INSERT_RLS.sql


