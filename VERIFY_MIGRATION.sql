-- Verify Migration Status
-- Run this to check if your migration was successful

-- 1. Check products table structure
SELECT 
    '✅ Step 1: Products Table Structure' as check_step,
    column_name,
    data_type,
    CASE 
        WHEN column_name = 'merchant_id' AND data_type = 'uuid' THEN '✅ CORRECT - UUID type'
        WHEN column_name = 'merchant_id' THEN '❌ WRONG - Should be UUID'
        ELSE 'OK'
    END as validation
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- 2. Check for new schema fields
SELECT 
    '✅ Step 2: New Schema Fields' as check_step,
    column_name,
    '✅ Present' as status
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products'
    AND column_name IN ('stock_qty', 'purity', 'metal_type', 'weight', 'gemstone', 
                        'discount_percent', 'color', 'dimensions', 'warranty', 
                        'sku', 'tags', 'shipping_charge', 'image_path')
ORDER BY column_name;

-- 3. Check foreign key to user_profiles
SELECT 
    '✅ Step 3: Foreign Key Check' as check_step,
    tc.constraint_name,
    tc.table_name,
    kcu.column_name,
    ccu.table_name AS foreign_table_name,
    CASE 
        WHEN ccu.table_name = 'user_profiles' THEN '✅ CORRECT - Links to user_profiles'
        ELSE '❌ WRONG - Should link to user_profiles'
    END as validation
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_name = kcu.constraint_name
JOIN information_schema.constraint_column_usage AS ccu
    ON ccu.constraint_name = tc.constraint_name
WHERE tc.constraint_type = 'FOREIGN KEY'
    AND tc.table_name = 'products'
    AND kcu.column_name = 'merchant_id';

-- 4. Check if user_profiles exists
SELECT 
    '✅ Step 4: user_profiles Table' as check_step,
    CASE 
        WHEN COUNT(*) > 0 THEN '✅ user_profiles table exists'
        ELSE '❌ user_profiles table missing'
    END as status,
    COUNT(*) as profile_count
FROM information_schema.tables 
WHERE table_schema = 'public' 
    AND table_name = 'user_profiles';

-- 5. Check products count
SELECT 
    '✅ Step 5: Products Count' as check_step,
    COUNT(*) as total_products,
    COUNT(*) FILTER (WHERE is_active = true) as active_products,
    CASE 
        WHEN COUNT(*) = 0 THEN '⚠️ No products yet - run ADD_TEST_PRODUCTS.sql'
        ELSE '✅ Products found'
    END as status
FROM products;

-- 6. Check cart foreign key (if cart table exists)
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart') THEN
        RAISE NOTICE '✅ cart table exists';
        
        -- Check foreign key
        IF EXISTS (
            SELECT 1 FROM information_schema.table_constraints 
            WHERE constraint_type = 'FOREIGN KEY'
            AND table_name = 'cart'
            AND constraint_name LIKE '%product%'
        ) THEN
            RAISE NOTICE '✅ cart foreign key to products exists';
        ELSE
            RAISE NOTICE '❌ cart foreign key missing - run FIX_CART_FOREIGN_KEY.sql';
        END IF;
    ELSE
        RAISE NOTICE '⚠️ cart table does not exist';
    END IF;
END $$;

-- Final summary
SELECT 
    '🎯 MIGRATION VERIFICATION COMPLETE' as status,
    'Check the results above to verify your migration status.' as message;
























