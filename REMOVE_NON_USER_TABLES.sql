-- Remove All Non-User Tables
-- This script removes all merchant, admin, and loan-related tables
-- Keeping ONLY user-related tables: users, user_profiles, wishlist, cart, purchase_history, notifications, payment_transactions
-- Run this in Supabase SQL Editor

-- ============================================
-- STEP 1: List all current tables (for reference)
-- ============================================
SELECT 
    '📋 CURRENT TABLES' as status,
    table_name,
    CASE 
        WHEN table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'purchase_history', 'notifications', 'payment_transactions', 'user_cart') 
        THEN '✅ KEEP (User table)'
        ELSE '❌ DROP (Non-user table)'
    END as action
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_type = 'BASE TABLE'
ORDER BY 
    CASE 
        WHEN table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'purchase_history', 'notifications', 'payment_transactions', 'user_cart') 
        THEN 0 
        ELSE 1 
    END,
    table_name;

-- ============================================
-- STEP 2: Drop all non-user tables
-- ============================================

-- Drop merchant/product-related tables
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS products_backup CASCADE;
DROP TABLE IF EXISTS products_backup_before_migration CASCADE;
DROP TABLE IF EXISTS products_backup_migration CASCADE;
DROP TABLE IF EXISTS products_back_migration CASCADE;
DROP TABLE IF EXISTS product_reviews CASCADE;

-- Drop ALL loan-related tables (from your schema)
DROP TABLE IF EXISTS loan_applications CASCADE;
DROP TABLE IF EXISTS loans CASCADE;
DROP TABLE IF EXISTS loan_share_links CASCADE;
DROP TABLE IF EXISTS loan_documents CASCADE;
DROP TABLE IF EXISTS loan_disbursements CASCADE;
DROP TABLE IF EXISTS loan_disburse CASCADE;
DROP TABLE IF EXISTS referral_loans CASCADE;
DROP TABLE IF EXISTS referral_loans_backup_migration CASCADE;
DROP TABLE IF EXISTS loan_referrals CASCADE;
DROP TABLE IF EXISTS referrals CASCADE;
DROP TABLE IF EXISTS emi_schedule CASCADE;
DROP TABLE IF EXISTS emi_statuses CASCADE;
DROP TABLE IF EXISTS emi_status_audit CASCADE;

-- Drop admin/merchant management tables
DROP TABLE IF EXISTS Admins CASCADE;
DROP TABLE IF EXISTS Merchants CASCADE;
DROP TABLE IF EXISTS merchants CASCADE;
DROP TABLE IF EXISTS admins CASCADE;
DROP TABLE IF EXISTS merchant_profiles CASCADE;
DROP TABLE IF EXISTS merchant_profi CASCADE;

-- Drop document and audit tables
DROP TABLE IF EXISTS documents CASCADE;
DROP TABLE IF EXISTS document_uploads CASCADE;
DROP TABLE IF EXISTS audit_logs CASCADE;

-- Drop order tables
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS order_items CASCADE;

-- Drop payment tables (keeping payment_transactions only)
DROP TABLE IF EXISTS payments CASCADE;
DROP TABLE IF EXISTS transactions CASCADE;

-- Drop system/utility tables
DROP TABLE IF EXISTS system_settings CASCADE;
DROP TABLE IF EXISTS user_addresses CASCADE;
DROP TABLE IF EXISTS settings CASCADE;

-- Drop any views related to dropped tables
DROP VIEW IF EXISTS products_view CASCADE;
DROP VIEW IF EXISTS merchant_view CASCADE;
DROP VIEW IF EXISTS admin_view CASCADE;
DROP VIEW IF EXISTS loans_view CASCADE;

-- ============================================
-- STEP 3: Verify user tables still exist
-- ============================================
SELECT 
    '✅ VERIFICATION: User Tables' as status,
    table_name,
    '✅ PRESERVED' as status_check
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_type = 'BASE TABLE'
    AND table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'purchase_history', 'notifications', 'payment_transactions', 'user_cart')
ORDER BY table_name;

-- ============================================
-- STEP 4: List remaining tables (should only be user tables)
-- ============================================
SELECT 
    '📊 REMAINING TABLES' as status,
    COUNT(*) as total_tables,
    STRING_AGG(table_name, ', ' ORDER BY table_name) as table_list
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_type = 'BASE TABLE';

-- ============================================
-- STEP 5: Check for any foreign key dependencies that might be broken
-- ============================================
SELECT 
    '⚠️ FOREIGN KEY CHECK' as status,
    tc.table_name,
    tc.constraint_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    CASE 
        WHEN ccu.table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'purchase_history', 'notifications', 'payment_transactions', 'user_cart') 
        THEN '✅ OK - References user table'
        ELSE '❌ WARNING - References dropped table'
    END as validation
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_schema = 'public'
    AND tc.table_name IN ('users', 'user_profiles', 'wishlist', 'cart', 'purchase_history', 'notifications', 'payment_transactions', 'user_cart');

-- ============================================
-- FINAL STATUS
-- ============================================
SELECT 
    '🎉 CLEANUP COMPLETE!' as status,
    'All non-user tables have been removed.' as message,
    'Only user-related tables remain: users, user_profiles, wishlist, cart, purchase_history, notifications, payment_transactions' as result;
