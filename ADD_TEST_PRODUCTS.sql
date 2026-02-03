-- Add Test Products to New Schema
-- Run this AFTER running the migration (RUN_THIS_MIGRATION.sql)
-- This script adds sample products so you can test the new schema

-- IMPORTANT: You need at least one user_profiles entry first!
-- If you don't have user_profiles, create one first:
-- INSERT INTO user_profiles (user_id, email, full_name) 
-- VALUES ('your-user-id-from-users-table', 'test@example.com', 'Test User');

-- Check if user_profiles exist
SELECT 
    'Checking user_profiles...' as status,
    COUNT(*) as profile_count,
    CASE 
        WHEN COUNT(*) > 0 THEN '✅ user_profiles exist - you can add products'
        ELSE '❌ No user_profiles found - create one first!'
    END as message
FROM user_profiles;

-- Get first user_profile ID to use as merchant_id
DO $$
DECLARE
    merchant_uuid UUID;
BEGIN
    -- Get first merchant_id from user_profiles
    SELECT id INTO merchant_uuid FROM user_profiles LIMIT 1;
    
    IF merchant_uuid IS NULL THEN
        RAISE EXCEPTION '❌ No user_profiles found! Create a user_profile first.';
    END IF;
    
    RAISE NOTICE 'Using merchant_id: %', merchant_uuid;
    
    -- Insert test products with new schema fields
    INSERT INTO products (
        merchant_id,
        name,
        description,
        price,
        image_url,
        category,
        purity,
        weight,
        metal_type,
        gemstone,
        discount_percent,
        stock_qty,
        is_active,
        color,
        dimensions,
        warranty,
        sku,
        tags,
        shipping_charge
    ) VALUES
    -- Product 1: Gold Ring
    (
        merchant_uuid,
        '22K Gold Diamond Ring',
        'Beautiful 22 karat gold ring with premium diamond',
        45000.00,
        'https://images.unsplash.com/photo-1515562141207-7a88fb7ce338?w=400',
        'Ring',
        '22K',
        12.5,
        'Gold',
        'Diamond',
        10.00,
        5,
        true,
        'Yellow',
        'Size 8',
        '1 Year Warranty',
        'GOLD-RING-001',
        'gold,diamond,ring,premium',
        500.00
    ),
    -- Product 2: Silver Necklace
    (
        merchant_uuid,
        'Sterling Silver Chain Necklace',
        'Elegant sterling silver chain necklace',
        8500.00,
        'https://images.unsplash.com/photo-1599643478518-a784e5dc4c8f?w=400',
        'Necklace',
        '925',
        25.0,
        'Silver',
        NULL,
        5.00,
        10,
        true,
        'Silver',
        '18 inches',
        '6 Months Warranty',
        'SILVER-NECK-001',
        'silver,necklace,chain',
        300.00
    ),
    -- Product 3: Platinum Earrings
    (
        merchant_uuid,
        'Platinum Stud Earrings',
        'Premium platinum stud earrings with pearls',
        28000.00,
        'https://images.unsplash.com/photo-1535632066927-ab7c9ab60908?w=400',
        'Earrings',
        '950',
        8.5,
        'Platinum',
        'Pearl',
        15.00,
        3,
        true,
        'White',
        '0.5 inches',
        '2 Years Warranty',
        'PLAT-EAR-001',
        'platinum,pearl,earrings,luxury',
        400.00
    ),
    -- Product 4: Gold Bracelet
    (
        merchant_uuid,
        '18K Gold Bangle Bracelet',
        'Traditional 18 karat gold bangle bracelet',
        32000.00,
        'https://images.unsplash.com/photo-1611591437281-46bf0be4432b?w=400',
        'Bracelet',
        '18K',
        15.0,
        'Gold',
        NULL,
        8.00,
        7,
        true,
        'Yellow',
        '2.5 inches diameter',
        '1 Year Warranty',
        'GOLD-BRAC-001',
        'gold,bracelet,bangle,traditional',
        350.00
    ),
    -- Product 5: Silver Pendant
    (
        merchant_uuid,
        'Silver Pendant with Ruby',
        'Exquisite silver pendant featuring a natural ruby',
        12000.00,
        'https://images.unsplash.com/photo-1573408301185-9146fe634ad0?w=400',
        'Pendant',
        '925',
        6.0,
        'Silver',
        'Ruby',
        12.00,
        4,
        true,
        'Silver',
        '1 inch x 0.75 inch',
        '6 Months Warranty',
        'SILVER-PEND-001',
        'silver,ruby,pendant,gemstone',
        250.00
    );
    
    RAISE NOTICE '✅ Successfully inserted 5 test products!';
END $$;

-- Verify products were added
SELECT 
    '✅ VERIFICATION: Products Added' as status,
    COUNT(*) as total_products,
    COUNT(*) FILTER (WHERE is_active = true) as active_products,
    COUNT(*) FILTER (WHERE stock_qty > 0) as in_stock_products
FROM products;

-- Show all products with new schema fields
SELECT 
    '📦 PRODUCT LIST' as section,
    name,
    metal_type,
    purity,
    gemstone,
    weight || 'g' as weight,
    '₹' || price::text as price,
    stock_qty as stock,
    is_active
FROM products
ORDER BY created_at DESC;

-- Final message
SELECT 
    '🎉 Test products added successfully!' as status,
    'Your Flutter app should now display these products.' as message,
    'Check the app - you should see 5 products with metal_type, purity, and gemstone fields.' as next_step;
























