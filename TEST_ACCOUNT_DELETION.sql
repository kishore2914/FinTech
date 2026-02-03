-- Test Account Deletion Permissions
-- This script helps test if account deletion will work
-- Run this to verify permissions before trying to delete an account

-- ============================================
-- IMPORTANT: Replace 'YOUR_EMAIL_HERE' with the actual email you want to test
-- ============================================
-- DO NOT run DELETE commands in this script - it's for testing only

-- 1. Check if user exists in user_profiles
SELECT 
    'User Check - user_profiles' as check_type,
    id,
    email,
    '✅ User exists' as status
FROM user_profiles
WHERE LOWER(email) = LOWER('YOUR_EMAIL_HERE')
LIMIT 1;

-- 2. Check if user exists in users table (if it exists)
SELECT 
    'User Check - users' as check_type,
    id,
    email,
    '✅ User exists' as status
FROM users
WHERE LOWER(email) = LOWER('YOUR_EMAIL_HERE')
LIMIT 1;

-- 3. Test if we can SELECT from user_profiles (basic permission check)
SELECT 
    'Permission Test - SELECT from user_profiles' as check_type,
    COUNT(*) as row_count,
    CASE 
        WHEN COUNT(*) > 0 THEN '✅ Can SELECT'
        ELSE '⚠️ No rows or permission issue'
    END as status
FROM user_profiles
WHERE LOWER(email) = LOWER('YOUR_EMAIL_HERE');

-- 4. Check RLS policies on user_profiles
SELECT 
    'RLS Policy Check - user_profiles' as check_type,
    policyname,
    cmd,
    roles,
    qual as using_expression
FROM pg_policies
WHERE schemaname = 'public'
AND tablename = 'user_profiles'
AND cmd = 'DELETE';

-- 5. Check RLS policies on users (if table exists)
SELECT 
    'RLS Policy Check - users' as check_type,
    policyname,
    cmd,
    roles,
    qual as using_expression
FROM pg_policies
WHERE schemaname = 'public'
AND tablename = 'users'
AND cmd = 'DELETE';

-- 6. Verify RLS is enabled
SELECT 
    'RLS Status Check' as check_type,
    tablename,
    rowsecurity as rls_enabled
FROM pg_tables
WHERE schemaname = 'public'
AND tablename IN ('user_profiles', 'users');

-- 7. Check DELETE permissions
SELECT 
    'DELETE Permission Check' as check_type,
    table_name,
    grantee,
    privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
AND table_name IN ('user_profiles', 'users')
AND privilege_type = 'DELETE';

-- ============================================
-- NOTE: To actually test deletion, you would need to:
-- 1. Be authenticated as the user
-- 2. Run the deletion from the app
-- 3. Check app logs for specific errors
-- ============================================




