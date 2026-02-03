-- Check if users and loan_applications tables exist
-- Run this to see why they might be missing from the verification results

-- Check if users table exists
SELECT 
    'Table Existence Check' as check_type,
    'users' as table_name,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = 'users'
            AND table_type = 'BASE TABLE'
        ) THEN '✅ EXISTS'
        ELSE '❌ DOES NOT EXIST'
    END as status;

-- Check if loan_applications table exists
SELECT 
    'Table Existence Check' as check_type,
    'loan_applications' as table_name,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = 'loan_applications'
            AND table_type = 'BASE TABLE'
        ) THEN '✅ EXISTS'
        ELSE '❌ DOES NOT EXIST'
    END as status;

-- Check RLS and policies for users table (if it exists)
SELECT 
    'users table RLS Check' as check_type,
    tablename,
    rowsecurity as rls_enabled,
    (SELECT COUNT(*) FROM pg_policies 
     WHERE schemaname = 'public' 
     AND tablename = 'users'
     AND cmd = 'DELETE') as delete_policy_count
FROM pg_tables 
WHERE schemaname = 'public' 
AND tablename = 'users';

-- Check RLS and policies for loan_applications table (if it exists)
SELECT 
    'loan_applications table RLS Check' as check_type,
    tablename,
    rowsecurity as rls_enabled,
    (SELECT COUNT(*) FROM pg_policies 
     WHERE schemaname = 'public' 
     AND tablename = 'loan_applications'
     AND cmd = 'DELETE') as delete_policy_count
FROM pg_tables 
WHERE schemaname = 'public' 
AND tablename = 'loan_applications';

-- List all tables in public schema to see what exists
SELECT 
    'All Tables in Public Schema' as info,
    tablename,
    rowsecurity as rls_enabled
FROM pg_tables 
WHERE schemaname = 'public'
ORDER BY tablename;




