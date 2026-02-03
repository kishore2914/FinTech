-- ============================================
-- COMPLETE DATABASE MIGRATION TO NEW SCHEMA
-- ============================================
-- Run this ENTIRE script in your Supabase SQL Editor
-- This will migrate your products table to the new schema
-- ============================================

-- STEP 1: Create user_profiles table if it doesn't exist
-- ============================================
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_schema = 'public' AND table_name = 'user_profiles'
    ) THEN
        -- Create user_profiles table
        CREATE TABLE public.user_profiles (
            id UUID NOT NULL DEFAULT gen_random_uuid(),
            user_id TEXT NOT NULL,
            email TEXT,
            full_name TEXT,
            phone TEXT,
            address TEXT,
            avatar_url TEXT,
            created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
            CONSTRAINT user_profiles_pkey PRIMARY KEY (id),
            CONSTRAINT user_profiles_user_id_fkey FOREIGN KEY (user_id) 
                REFERENCES public.users(id) ON DELETE CASCADE
        ) TABLESPACE pg_default;

        -- Create index on user_id
        CREATE INDEX IF NOT EXISTS idx_user_profiles_user_id 
            ON public.user_profiles USING btree (user_id) 
            TABLESPACE pg_default;

        -- Grant permissions
        GRANT ALL ON TABLE public.user_profiles TO authenticated;
        GRANT ALL ON TABLE public.user_profiles TO anon;
        GRANT ALL ON TABLE public.user_profiles TO service_role;

        RAISE NOTICE '✅ user_profiles table created';
    ELSE
        RAISE NOTICE '✅ user_profiles table already exists';
    END IF;
END $$;

-- STEP 2: Backup existing products (optional but recommended)
-- ============================================
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'products') THEN
        CREATE TABLE IF NOT EXISTS products_backup_before_migration AS 
        SELECT * FROM products;
        RAISE NOTICE '✅ Products backed up to products_backup_before_migration';
    ELSE
        RAISE NOTICE '⚠️ No existing products table to backup';
    END IF;
END $$;

-- STEP 3: Drop ALL old products tables and constraints
-- ============================================
-- Drop foreign key constraints first
DO $$ 
BEGIN
    -- Drop foreign key constraint if it exists
    IF EXISTS (
        SELECT 1 FROM information_schema.table_constraints 
        WHERE constraint_name = 'products_merchant_id_fkey'
        AND table_name = 'products'
    ) THEN
        ALTER TABLE products DROP CONSTRAINT products_merchant_id_fkey;
        RAISE NOTICE '✅ Dropped old foreign key constraint';
    END IF;
END $$;

-- Drop all indexes
DROP INDEX IF EXISTS idx_products_merchant_id;
DROP INDEX IF EXISTS idx_products_created_at;
DROP INDEX IF EXISTS idx_products_is_active;
DROP INDEX IF EXISTS idx_products_category;
DROP INDEX IF EXISTS idx_products_sku;
DROP INDEX IF EXISTS idx_products_category ON products;
DROP INDEX IF EXISTS idx_products_is_active ON products;

-- Drop the old products table completely
DROP TABLE IF EXISTS public.products CASCADE;
DROP TABLE IF EXISTS products CASCADE;

-- STEP 4: Create NEW products table with exact schema
-- ============================================
CREATE TABLE public.products (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL,
    name TEXT NOT NULL,
    description TEXT NULL,
    price NUMERIC NULL,
    image_path TEXT NULL,
    image_url TEXT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    category TEXT NULL,
    purity TEXT NULL,
    weight NUMERIC NULL,
    metal_type TEXT NULL,
    gemstone TEXT NULL,
    discount_percent NUMERIC NULL,
    stock_qty INTEGER NULL,
    is_active BOOLEAN NULL DEFAULT TRUE,
    color TEXT NULL,
    dimensions TEXT NULL,
    warranty TEXT NULL,
    sku TEXT NULL,
    tags TEXT NULL,
    shipping_charge NUMERIC NULL,
    CONSTRAINT products_pkey PRIMARY KEY (id),
    CONSTRAINT products_merchant_id_fkey FOREIGN KEY (merchant_id) 
        REFERENCES public.user_profiles (id) ON DELETE CASCADE
) TABLESPACE pg_default;

-- STEP 5: Create indexes exactly as specified
-- ============================================
CREATE INDEX IF NOT EXISTS idx_products_merchant_id 
    ON public.products USING btree (merchant_id) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_created_at 
    ON public.products USING btree (created_at DESC) 
    TABLESPACE pg_default;

-- Additional useful indexes
CREATE INDEX IF NOT EXISTS idx_products_is_active 
    ON public.products USING btree (is_active) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_category 
    ON public.products USING btree (category) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_sku 
    ON public.products USING btree (sku) 
    TABLESPACE pg_default;

-- STEP 6: Grant permissions
-- ============================================
GRANT ALL ON TABLE public.products TO authenticated;
GRANT ALL ON TABLE public.products TO anon;
GRANT ALL ON TABLE public.products TO service_role;

-- STEP 7: Verify the migration
-- ============================================
-- Check table structure
SELECT 
    '✅ TABLE STRUCTURE VERIFICATION' as status,
    column_name, 
    data_type, 
    is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- Check foreign key
SELECT 
    '✅ FOREIGN KEY VERIFICATION' as status,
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
    AND tc.table_name = 'products';

-- Check merchant_id type (MUST be UUID)
SELECT 
    '✅ MERCHANT_ID TYPE CHECK' as status,
    column_name,
    data_type,
    CASE 
        WHEN data_type = 'uuid' THEN '✅ CORRECT - merchant_id is UUID (NEW SCHEMA)'
        ELSE '❌ WRONG - merchant_id should be UUID'
    END as validation
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products'
    AND column_name = 'merchant_id';

-- Check new schema fields exist
SELECT 
    '✅ NEW SCHEMA FIELDS CHECK' as status,
    column_name,
    CASE 
        WHEN column_name IN ('stock_qty', 'purity', 'metal_type', 'weight', 'gemstone', 
                              'discount_percent', 'color', 'dimensions', 'warranty', 
                              'sku', 'tags', 'shipping_charge', 'image_path') 
        THEN '✅ Present'
        ELSE 'Missing'
    END as status
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products'
    AND column_name IN ('stock_qty', 'purity', 'metal_type', 'weight', 'gemstone', 
                        'discount_percent', 'color', 'dimensions', 'warranty', 
                        'sku', 'tags', 'shipping_charge', 'image_path')
ORDER BY column_name;

-- Count products (should be 0 for fresh migration)
SELECT 
    '✅ TABLE STATUS' as status,
    COUNT(*) as total_rows,
    COUNT(*) FILTER (WHERE is_active = true) as active_rows
FROM public.products;

-- ============================================
-- MIGRATION COMPLETE!
-- ============================================
SELECT '🎉 MIGRATION COMPLETE! New products table schema is active.' as final_status;

-- ============================================
-- NEXT STEPS:
-- ============================================
-- 1. Insert test product to verify it works:
--    (You'll need a UUID from user_profiles table)
--
--    INSERT INTO products (
--        merchant_id, name, description, price,
--        purity, weight, metal_type, gemstone,
--        stock_qty, is_active, category
--    ) VALUES (
--        (SELECT id FROM user_profiles LIMIT 1),
--        'Test Gold Ring',
--        'Beautiful 22K gold ring',
--        25000.00,
--        '22K',
--        10.5,
--        'Gold',
--        'Diamond',
--        5,
--        true,
--        'Ring'
--    );
--
-- 2. Verify in your Flutter app - products should now load from new schema
-- 3. Check console logs for: "✅ Filtered to X products from NEW schema"
-- ============================================
























