-- ============================================
-- 🚀 RUN THIS COMPLETE MIGRATION SCRIPT
-- ============================================
-- Copy and paste this ENTIRE script into Supabase SQL Editor
-- Then click "RUN" to execute
-- ============================================

-- STEP 1: Drop existing user_profiles table if it exists (to fix type mismatch)
-- ============================================
DROP TABLE IF EXISTS public.user_profiles CASCADE;
DROP INDEX IF EXISTS idx_user_profiles_user_id;

-- STEP 2: Create user_profiles table with correct UUID type
-- ============================================
CREATE TABLE public.user_profiles (
    id UUID NOT NULL DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,  -- Changed from TEXT to UUID to match users.id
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

CREATE INDEX IF NOT EXISTS idx_user_profiles_user_id 
    ON public.user_profiles USING btree (user_id) 
    TABLESPACE pg_default;

GRANT ALL ON TABLE public.user_profiles TO authenticated;
GRANT ALL ON TABLE public.user_profiles TO anon;
GRANT ALL ON TABLE public.user_profiles TO service_role;

SELECT '✅ user_profiles table created with UUID user_id' as status;

-- STEP 3: Backup existing products (optional)
-- ============================================
DO $$ 
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'products') THEN
        CREATE TABLE IF NOT EXISTS products_backup_before_migration AS 
        SELECT * FROM products;
        RAISE NOTICE '✅ Products backed up to products_backup_before_migration';
    END IF;
END $$;

-- STEP 4: Drop old products table completely
-- ============================================
DROP TABLE IF EXISTS public.products CASCADE;
DROP TABLE IF EXISTS products CASCADE;

-- Drop all related indexes
DROP INDEX IF EXISTS idx_products_merchant_id;
DROP INDEX IF EXISTS idx_products_created_at;
DROP INDEX IF EXISTS idx_products_is_active;
DROP INDEX IF EXISTS idx_products_category;
DROP INDEX IF EXISTS idx_products_sku;

-- STEP 5: Create NEW products table with your exact schema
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

-- STEP 6: Create indexes
-- ============================================
CREATE INDEX IF NOT EXISTS idx_products_merchant_id 
    ON public.products USING btree (merchant_id) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_created_at 
    ON public.products USING btree (created_at DESC) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_is_active 
    ON public.products USING btree (is_active) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_category 
    ON public.products USING btree (category) 
    TABLESPACE pg_default;

CREATE INDEX IF NOT EXISTS idx_products_sku 
    ON public.products USING btree (sku) 
    TABLESPACE pg_default;

-- STEP 7: Grant permissions
-- ============================================
GRANT ALL ON TABLE public.products TO authenticated;
GRANT ALL ON TABLE public.products TO anon;
GRANT ALL ON TABLE public.products TO service_role;

-- STEP 7.5: Fix cart table foreign key (recreate relationship with new products table)
-- ============================================
DO $$ 
BEGIN
    -- Check if cart table exists (could be 'cart' or 'user_cart')
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'cart') THEN
        -- Drop old foreign key if exists
        ALTER TABLE cart DROP CONSTRAINT IF EXISTS cart_product_id_fkey;
        ALTER TABLE cart DROP CONSTRAINT IF EXISTS fk_cart_product;
        
        -- Recreate foreign key to new products table
        ALTER TABLE cart 
            ADD CONSTRAINT cart_product_id_fkey 
            FOREIGN KEY (product_id) 
            REFERENCES public.products(id) 
            ON DELETE CASCADE;
            
        RAISE NOTICE '✅ Fixed cart table foreign key to products';
    ELSIF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'user_cart') THEN
        -- Drop old foreign key if exists
        ALTER TABLE user_cart DROP CONSTRAINT IF EXISTS user_cart_product_id_fkey;
        ALTER TABLE user_cart DROP CONSTRAINT IF EXISTS fk_user_cart_product;
        
        -- Recreate foreign key to new products table
        ALTER TABLE user_cart 
            ADD CONSTRAINT user_cart_product_id_fkey 
            FOREIGN KEY (product_id) 
            REFERENCES public.products(id) 
            ON DELETE CASCADE;
            
        RAISE NOTICE '✅ Fixed user_cart table foreign key to products';
    ELSE
        RAISE NOTICE '⚠️ No cart table found (cart or user_cart)';
    END IF;
END $$;

-- STEP 8: Verification
-- ============================================
-- Verify table structure
SELECT 
    '✅ VERIFICATION: Table Structure' as check_type,
    column_name, 
    data_type,
    CASE 
        WHEN column_name = 'merchant_id' AND data_type = 'uuid' THEN '✅ CORRECT'
        WHEN column_name = 'merchant_id' THEN '❌ WRONG - Should be UUID'
        ELSE 'OK'
    END as validation
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products' 
ORDER BY ordinal_position;

-- Verify foreign key
SELECT 
    '✅ VERIFICATION: Foreign Key' as check_type,
    CASE 
        WHEN COUNT(*) > 0 THEN '✅ Foreign key to user_profiles exists'
        ELSE '❌ Foreign key missing'
    END as status
FROM information_schema.table_constraints 
WHERE constraint_type = 'FOREIGN KEY'
    AND table_name = 'products'
    AND constraint_name = 'products_merchant_id_fkey';

-- Verify new schema fields
SELECT 
    '✅ VERIFICATION: New Schema Fields' as check_type,
    COUNT(*) as new_fields_count,
    CASE 
        WHEN COUNT(*) >= 13 THEN '✅ All new fields present'
        ELSE '⚠️ Some fields missing'
    END as status
FROM information_schema.columns 
WHERE table_schema = 'public' 
    AND table_name = 'products'
    AND column_name IN ('stock_qty', 'purity', 'metal_type', 'weight', 'gemstone', 
                        'discount_percent', 'color', 'dimensions', 'warranty', 
                        'sku', 'tags', 'shipping_charge', 'image_path');

-- Final status
SELECT 
    '🎉 MIGRATION COMPLETE!' as status,
    'New products table schema is active and ready to use.' as message,
    'You can now insert products with the new schema structure.' as next_step;

