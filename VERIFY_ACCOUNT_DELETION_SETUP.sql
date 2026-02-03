-- Verify Account Deletion RLS Setup
-- Run this AFTER running FIX_ACCOUNT_DELETION_RLS.sql
-- This will help diagnose any remaining issues

-- ============================================
-- 1. Check RLS Status on All Tables
-- ============================================
SELECT 
    'RLS Status Check' as check_type,
    tablename,
    CASE 
        WHEN rowsecurity THEN '✅ ENABLED'
        ELSE '❌ DISABLED'
    END as rls_status
FROM pg_tables 
WHERE schemaname = 'public' 
AND tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
ORDER BY tablename;

-- ============================================
-- 2. Check DELETE Policies on All Tables
-- ============================================
SELECT 
    'DELETE Policies Check' as check_type,
    tablename,
    policyname,
    roles,
    CASE 
        WHEN cmd = 'DELETE' THEN '✅ DELETE Policy'
        ELSE cmd
    END as policy_type
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
AND cmd = 'DELETE'
ORDER BY tablename, policyname;

-- ============================================
-- 3. Count DELETE Policies per Table
-- ============================================
SELECT 
    'Policy Count Check' as check_type,
    tablename,
    COUNT(*) as delete_policy_count,
    CASE 
        WHEN COUNT(*) >= 1 THEN '✅ Has DELETE Policy'
        ELSE '❌ MISSING DELETE Policy'
    END as status
FROM pg_policies 
WHERE schemaname = 'public' 
AND tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
AND cmd = 'DELETE'
GROUP BY tablename
ORDER BY tablename;

-- ============================================
-- 4. Check DELETE Permissions
-- ============================================
SELECT 
    'DELETE Permissions Check' as check_type,
    table_name,
    grantee,
    privilege_type
FROM information_schema.role_table_grants
WHERE table_schema = 'public'
AND table_name IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
AND privilege_type = 'DELETE'
ORDER BY table_name, grantee;

-- ============================================
-- 5. Summary - All Tables Status
-- ============================================
SELECT 
    t.tablename,
    CASE WHEN t.rowsecurity THEN '✅' ELSE '❌' END as rls_enabled,
    COALESCE(p.policy_count, 0) as delete_policy_count,
    CASE 
        WHEN t.rowsecurity AND COALESCE(p.policy_count, 0) >= 1 THEN '✅ READY'
        WHEN NOT t.rowsecurity THEN '❌ RLS DISABLED'
        WHEN COALESCE(p.policy_count, 0) = 0 THEN '❌ NO DELETE POLICY'
        ELSE '⚠️ CHECK MANUALLY'
    END as status
FROM pg_tables t
LEFT JOIN (
    SELECT tablename, COUNT(*) as policy_count
    FROM pg_policies
    WHERE schemaname = 'public' AND cmd = 'DELETE'
    GROUP BY tablename
) p ON t.tablename = p.tablename
WHERE t.schemaname = 'public' 
AND t.tablename IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
ORDER BY t.tablename;

-- ============================================
-- 6. Check for Foreign Key Constraints
-- ============================================
-- This helps identify if foreign keys might be blocking deletion
SELECT 
    'Foreign Key Check' as check_type,
    tc.table_name as referencing_table,
    kcu.column_name as referencing_column,
    ccu.table_name as referenced_table,
    ccu.column_name as referenced_column,
    tc.constraint_name,
    CASE 
        WHEN rc.delete_rule = 'CASCADE' THEN '✅ CASCADE (auto-deletes)'
        WHEN rc.delete_rule = 'RESTRICT' THEN '⚠️ RESTRICT (may block)'
        WHEN rc.delete_rule = 'NO ACTION' THEN '⚠️ NO ACTION (may block)'
        ELSE rc.delete_rule
    END as delete_rule
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
JOIN information_schema.referential_constraints AS rc
    ON rc.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
AND tc.table_schema = 'public'
AND (tc.table_name IN ('user_profiles', 'users', 'addresses', 'cart', 'wishlist', 'loan_applications', 'orders', 'product_loans', 'loans')
     OR ccu.table_name IN ('user_profiles', 'users'))
ORDER BY tc.table_name, ccu.table_name;




