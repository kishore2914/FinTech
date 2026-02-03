-- Comprehensive Diagnostic Script for Account Deletion Issues
-- Run this to identify exactly what's blocking account deletion

-- ============================================
-- 1. Check if delete_auth_user function exists
-- ============================================
SELECT 
    'Function Check' as check_type,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM pg_proc 
            WHERE proname = 'delete_auth_user'
        ) THEN '✅ delete_auth_user function EXISTS'
        ELSE '❌ delete_auth_user function MISSING - Run DELETE_AUTH_USER_FUNCTION.sql FIRST!'
    END as status;

-- Show function details if it exists
SELECT 
    'Function Details' as check_type,
    proname as function_name,
    proargtypes::regtype[] as argument_types,
    prosecdef as is_security_definer
FROM pg_proc
WHERE proname = 'delete_auth_user';

-- ============================================
-- 2. Check RLS and DELETE policies for ALL tables
-- ============================================
SELECT 
    'Complete RLS Check' as check_type,
    t.tablename,
    t.rowsecurity as rls_enabled,
    COALESCE(p.delete_policy_count, 0) as delete_policy_count,
    CASE 
        WHEN t.rowsecurity = false THEN '❌ RLS DISABLED'
        WHEN COALESCE(p.delete_policy_count, 0) = 0 THEN '❌ NO DELETE POLICY'
        WHEN COALESCE(p.delete_policy_count, 0) >= 1 THEN '✅ READY'
        ELSE '⚠️ CHECK MANUALLY'
    END as status
FROM pg_tables t
LEFT JOIN (
    SELECT tablename, COUNT(*) as delete_policy_count
    FROM pg_policies
    WHERE schemaname = 'public' AND cmd = 'DELETE'
    GROUP BY tablename
) p ON t.tablename = p.tablename
WHERE t.schemaname = 'public' 
AND t.tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
ORDER BY t.tablename;

-- ============================================
-- 3. List ALL DELETE policies for each table
-- ============================================
SELECT 
    'DELETE Policies Detail' as check_type,
    tablename,
    policyname,
    roles,
    qual as using_expression,
    with_check as with_check_expression
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
AND cmd = 'DELETE'
ORDER BY tablename, policyname;

-- ============================================
-- 4. Check DELETE permissions
-- ============================================
SELECT 
    'DELETE Permissions' as check_type,
    table_name,
    grantee,
    privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
AND table_name IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
AND privilege_type = 'DELETE'
ORDER BY table_name, grantee;

-- ============================================
-- 5. Check if tables exist
-- ============================================
SELECT 
    'Table Existence' as check_type,
    table_name,
    CASE 
        WHEN EXISTS (
            SELECT 1 FROM information_schema.tables 
            WHERE table_schema = 'public' 
            AND table_name = t.table_name
        ) THEN '✅ EXISTS'
        ELSE '❌ DOES NOT EXIST'
    END as status
FROM (VALUES 
    ('user_profiles'),
    ('users'),
    ('addresses'),
    ('cart'),
    ('wishlist'),
    ('loan_applications'),
    ('orders'),
    ('product_loans'),
    ('loans')
) AS t(table_name)
ORDER BY table_name;

-- ============================================
-- 6. Summary - What needs to be fixed
-- ============================================
SELECT 
    'SUMMARY' as check_type,
    CASE 
        WHEN NOT EXISTS (SELECT 1 FROM pg_proc WHERE proname = 'delete_auth_user') 
        THEN '❌ CRITICAL: delete_auth_user function is missing. Run DELETE_AUTH_USER_FUNCTION.sql'
        WHEN EXISTS (
            SELECT 1 FROM pg_tables t
            LEFT JOIN (
                SELECT tablename FROM pg_policies
                WHERE schemaname = 'public' AND cmd = 'DELETE'
                GROUP BY tablename
            ) p ON t.tablename = p.tablename
            WHERE t.schemaname = 'public' 
            AND t.tablename IN ('user_profiles', 'users')
            AND t.rowsecurity = true
            AND p.tablename IS NULL
        )
        THEN '❌ CRITICAL: user_profiles or users table missing DELETE policies'
        WHEN EXISTS (
            SELECT 1 FROM pg_tables 
            WHERE schemaname = 'public' 
            AND tablename IN ('user_profiles', 'users')
            AND rowsecurity = false
        )
        THEN '❌ CRITICAL: RLS is disabled on user_profiles or users table'
        ELSE '✅ All critical checks passed. Check app logs for specific error.'
    END as diagnosis;




