-- Check RLS status and policies for loans table
-- Run this to see what's currently configured

-- 1. Check if RLS is enabled
SELECT 
    'RLS Status for loans table:' as check_type,
    CASE 
        WHEN relforcerowsecurity THEN '✅ ENABLED'
        ELSE '❌ DISABLED'
    END as status,
    relforcerowsecurity as rls_enabled
FROM pg_class 
WHERE relname = 'loans' 
    AND relnamespace = (SELECT oid FROM pg_namespace WHERE nspname = 'public');

-- 2. List all policies for loans table
SELECT 
    'All Policies for loans table:' as check_type,
    policyname as policy_name,
    cmd as operation,
    roles::text as roles,
    CASE 
        WHEN cmd = 'INSERT' AND roles::text LIKE '%anon%' THEN '✅ Anonymous INSERT'
        WHEN cmd = 'INSERT' AND roles::text LIKE '%authenticated%' THEN '✅ Authenticated INSERT'
        ELSE 'Other policy'
    END as policy_type
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans'
ORDER BY cmd, policyname;

-- 3. Count policies by operation
SELECT 
    'Policy Summary:' as check_type,
    cmd as operation,
    COUNT(*) as policy_count,
    string_agg(DISTINCT roles::text, ', ') as roles
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans'
GROUP BY cmd
ORDER BY cmd;

-- 4. Specifically check INSERT policies
SELECT 
    'INSERT Policies Check:' as check_type,
    COUNT(*) FILTER (WHERE roles::text LIKE '%anon%') as anon_insert_policies,
    COUNT(*) FILTER (WHERE roles::text LIKE '%authenticated%') as authenticated_insert_policies,
    COUNT(*) as total_insert_policies,
    CASE 
        WHEN COUNT(*) FILTER (WHERE roles::text LIKE '%anon%') > 0 
         AND COUNT(*) FILTER (WHERE roles::text LIKE '%authenticated%') > 0 
        THEN '✅ Both INSERT policies exist'
        ELSE '❌ Missing INSERT policies'
    END as status
FROM pg_policies 
WHERE schemaname = 'public' 
    AND tablename = 'loans' 
    AND cmd = 'INSERT';


