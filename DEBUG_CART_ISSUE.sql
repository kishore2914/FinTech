-- Debug Cart Issue - Check what's happening
-- Run this in Supabase SQL Editor to diagnose cart problems

-- 1. Check if cart table exists
SELECT 
    'Cart Table Check' as check_type,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'cart')
        THEN '✅ cart table EXISTS'
        ELSE '❌ cart table DOES NOT EXIST'
    END as status;

-- 2. Check cart table structure
SELECT 
    'Cart Table Structure' as check_type,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'public'
    AND table_name = 'cart'
ORDER BY ordinal_position;

-- 3. Count items in cart table
SELECT 
    'Cart Items Count' as check_type,
    COUNT(*) as total_items,
    COUNT(DISTINCT user_id) as unique_users,
    COUNT(DISTINCT product_id) as unique_products
FROM cart;

-- 4. Show all cart items with details
SELECT 
    'All Cart Items' as check_type,
    id,
    user_id,
    product_id,
    quantity,
    created_at
FROM cart
ORDER BY created_at DESC
LIMIT 20;

-- 5. Check if products table exists and has products
SELECT 
    'Products Table Check' as check_type,
    CASE 
        WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'products')
        THEN '✅ products table EXISTS'
        ELSE '❌ products table DOES NOT EXIST'
    END as status,
    (SELECT COUNT(*) FROM products) as product_count;

-- 6. Check foreign key relationship
SELECT 
    'Foreign Key Check' as check_type,
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    ccu.column_name AS foreign_column_name
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_schema = 'public'
    AND tc.table_name = 'cart';

-- 7. Test join between cart and products
SELECT 
    'Cart-Products Join Test' as check_type,
    c.id as cart_id,
    c.user_id,
    c.product_id,
    c.quantity,
    p.id as product_exists,
    p.name as product_name,
    p.price
FROM cart c
LEFT JOIN products p ON c.product_id = p.id
ORDER BY c.created_at DESC
LIMIT 10;

-- 8. Check RLS policies on cart table
SELECT 
    'RLS Status' as check_type,
    tablename,
    CASE 
        WHEN rowsecurity THEN '❌ RLS ENABLED'
        ELSE '✅ RLS DISABLED'
    END as rls_status
FROM pg_tables
WHERE schemaname = 'public'
    AND tablename = 'cart';

-- 9. Check permissions
SELECT 
    'Permissions Check' as check_type,
    grantee,
    privilege_type
FROM information_schema.table_privileges
WHERE table_schema = 'public'
    AND table_name = 'cart'
ORDER BY grantee, privilege_type;























